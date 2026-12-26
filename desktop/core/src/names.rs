//! Discord names as the game can show them.

const LONGEST: usize = 32;

/// Keeps what the game fonts can draw, without the `|` that starts an escape
/// sequence in the game. A name made only of symbols becomes `None`.
pub fn clean(name: &str) -> Option<String> {
    let kept: String = name
        .chars()
        .map(|c| if c.is_whitespace() { ' ' } else { c })
        .filter(|&c| !c.is_control() && c != '|' && drawable(c))
        .collect();
    let mut result = String::new();
    for word in kept.split(' ').filter(|word| !word.is_empty()) {
        if !result.is_empty() {
            result.push(' ');
        }
        result.push_str(word);
    }
    let result: String = result.chars().take(LONGEST).collect();
    let result = result.trim().to_string();
    result.chars().any(char::is_alphanumeric).then_some(result)
}

fn drawable(c: char) -> bool {
    matches!(c as u32, 0x20..=0x7E | 0xA1..=0xFF | 0x152 | 0x153 | 0x160 | 0x161 | 0x178 | 0x17D | 0x17E)
}

#[cfg(test)]
mod tests {
    use super::clean;

    #[test]
    fn keeps_letters_and_drops_symbols_and_game_escapes() {
        assert_eq!(clean("  Mùzio \u{1F40D}  Visconti\n").as_deref(), Some("Mùzio Visconti"));
        assert_eq!(clean("|cffff0000Rosso|r").as_deref(), Some("cffff0000Rossor"));
        assert_eq!(clean("\u{1F40D}\u{1F40D}"), None);
        assert_eq!(clean(&"a".repeat(90)).unwrap().len(), 32);
    }
}
