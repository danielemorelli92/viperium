//! Keeps the addon at the newest version, also while the game is open: the
//! client reads changed files at the next `/reload`, added ones when it starts.

use crate::engine::{Context, Feature, Method, Outcome, Update};
use crate::release::{self, Offer};
use crate::Result;

pub const NAME: &str = "updates";
const RELEASES: &str = "https://api.github.com/repos/danielemorelli92/viperium/releases?per_page=100";
const MOST_PAGES: usize = 10;
/// Four requests an hour, against the sixty that GitHub allows to an address.
pub const CHECK: u64 = 15 * 60;

#[derive(Default)]
pub struct Updates {
    asked: bool,
    /// The address and the content of a verified package that could not be put in
    /// place. A folder may stay in use for hours: it is not downloaded again.
    waiting: Option<(String, Vec<u8>)>,
}

impl Updates {
    /// An installation requested by the user, who sees the window already.
    pub fn asked() -> Updates {
        Updates { asked: true, waiting: None }
    }
}

/// The published versions, newest first. The last stable one may come after more
/// trials than a page holds: without it everybody would get the trials.
fn offers(context: &Context) -> Result<Vec<Offer>> {
    let mut offers = Vec::new();
    for page in 1..=MOST_PAGES {
        let reply = context.system.request(Method::Get, &format!("{RELEASES}&page={page}"), None)?;
        let found = match reply.status {
            200 => release::read_offers(&reply.text())?,
            403 | 429 => return Err("GitHub chiede di aspettare: riprovo più tardi".into()),
            status => return Err(format!("GitHub non risponde come previsto (codice {status})")),
        };
        let stable = found.iter().any(|offer| !offer.trial && offer.suspended.is_none());
        let last = found.is_empty() || stable || context.settings.trials;
        offers.extend(found);
        if last {
            break;
        }
    }
    offers.sort_by_key(|offer| std::cmp::Reverse(offer.version));
    Ok(offers)
}

/// Tells the app where its own next version is, with the addon left as it is.
pub fn look_for_app(context: &mut Context) -> Result<()> {
    let offers = offers(context)?;
    *context.app = release::best(&offers, context.settings.trials).and_then(|offer| offer.app.clone());
    Ok(())
}

fn download(context: &Context, url: &str) -> Result<Vec<u8>> {
    let reply = context.system.request(Method::Get, url, None)?;
    if reply.status == 200 {
        Ok(reply.body)
    } else {
        Err(format!("Il pacchetto non si scarica (codice {})", reply.status))
    }
}

/// A package that is really ours.
fn package(context: &Context, archive: &str, signature: &str) -> Result<Vec<u8>> {
    let archive = download(context, archive)?;
    let signature = String::from_utf8(download(context, signature)?).unwrap_or_default();
    release::verify(&archive, &signature, context.key)?;
    Ok(archive)
}

impl Feature for Updates {
    fn name(&self) -> &'static str {
        NAME
    }

    fn starts_on(&self) -> bool {
        true
    }

    fn run(&mut self, context: &mut Context) -> Result<Outcome> {
        let asked = std::mem::take(&mut self.asked);
        if context.key.is_empty() {
            return Err("Questa copia dell'app è di prova e non può verificare gli aggiornamenti".into());
        }
        let offers = offers(context)?;
        let addons = context.client.addons();
        let installed = release::installed(&addons);
        let best = release::best(&offers, context.settings.trials);
        *context.app = best.and_then(|offer| offer.app.clone());
        // The game reads a new folder only when it starts, so ViperiumDB arrives
        // for the first time while it is closed. Until then everything stays in
        // the folder of Viperium.
        let data = release::data_installed(&addons);
        let split = |offer: &Offer| offer.split.clone().filter(|_| data.is_some() || !context.playing);
        let newer = best.is_some_and(|offer| Some(offer.version) > installed);
        let incomplete = best.is_some_and(|offer| {
            Some(offer.version) == installed && data != installed && split(offer).is_some()
        }) && !release::development(&addons);
        let Some(offer) = best.filter(|_| newer || incomplete) else {
            // Suspended versions matter only while nothing newer replaces them.
            tell_suspended(context, &offers);
            return match installed {
                Some(version) if context.feed.suspended.contains_key(&version.to_string()) => Ok(Outcome {
                    text: format!("La versione {version} è sospesa: appena esce la prossima la installo"),
                    again: CHECK,
                }),
                Some(version) => Ok(Outcome { text: format!("Viperium {version} è aggiornato"), again: CHECK }),
                None => Err("Non c'è ancora una versione da installare".into()),
            };
        };
        release::replaceable(&addons)?;
        let (address, signature) =
            split(offer).unwrap_or_else(|| (offer.archive.clone(), offer.signature.clone()));
        let archive = match self.waiting.take().filter(|(known, _)| *known == address) {
            Some((_, archive)) => archive,
            None => package(context, &address, &signature)?,
        };
        let known = release::listed(&addons);
        if let Err(e) = release::install(&archive, offer.version, &addons, context.playing) {
            self.waiting = Some((address, archive));
            return Err(e);
        }
        tell_suspended(context, &offers);
        let version = offer.version.to_string();
        if !newer {
            // The same version, now in two folders: nothing new to tell.
            return Ok(Outcome { text: format!("Viperium {version} è aggiornato"), again: CHECK });
        }
        // An earlier update of the same game may still wait for a new start.
        let waits = context.playing && context.memory.update.as_ref().is_some_and(|last| last.reload && last.restart);
        let update = Update {
            at: context.now,
            version: version.clone(),
            notes: offer.notes.clone(),
            reload: context.playing,
            restart: waits || !release::listed(&addons).is_subset(&known),
            // Who pressed the button reads it in the window of the app.
            told: asked || !context.playing,
        };
        if !asked {
            let mut lines = update.notes.clone();
            if update.reload {
                let how = if update.restart { "Per usarla chiudi e riapri il gioco." } else { "Per usarla subito scrivi /reload in gioco." };
                lines.push(how.into());
            }
            context.system.notify(&format!("Viperium {version} installato"), &lines.join("\n"));
        }
        context.memory.update = Some(update);
        Ok(Outcome { text: format!("Viperium {version} installato"), again: CHECK })
    }

    fn stop(&mut self, _: &mut Context) {
        self.waiting = None;
    }
}

/// For the addon, and for the next start of the app, which may find no network.
fn tell_suspended(context: &mut Context, offers: &[Offer]) {
    context.feed.suspended = offers
        .iter()
        .filter_map(|offer| Some((offer.version.to_string(), offer.suspended.clone()?)))
        .collect();
    context.memory.suspended = context.feed.suspended.clone();
}
