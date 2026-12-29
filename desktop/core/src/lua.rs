//! The Lua subset of a SavedVariables file: `Name = literal`, with nested
//! tables. The file is data and is never run.

use crate::Result;

const DEEPEST: usize = 64;

#[derive(Clone, Debug, PartialEq)]
pub enum Value {
    Nil,
    Bool(bool),
    Number(f64),
    Text(String),
    /// Entries in file order. A list entry has its position as the key.
    Table(Vec<(Value, Value)>),
}

impl Value {
    pub fn get(&self, key: &str) -> Option<&Value> {
        match self {
            Value::Table(rows) => rows
                .iter()
                .find(|(name, _)| matches!(name, Value::Text(text) if text == key))
                .map(|(_, value)| value),
            _ => None,
        }
    }

    pub fn text(&self) -> Option<&str> {
        match self {
            Value::Text(text) => Some(text),
            _ => None,
        }
    }

    pub fn integer(&self) -> Option<u64> {
        match self {
            Value::Number(n) if *n >= 0.0 && *n <= 9_007_199_254_740_991.0 && n.fract() == 0.0 => {
                Some(*n as u64)
            }
            _ => None,
        }
    }

    pub fn values(&self) -> impl Iterator<Item = &Value> {
        let rows: &[(Value, Value)] = match self {
            Value::Table(rows) => rows,
            _ => &[],
        };
        rows.iter().map(|(_, value)| value)
    }
}

/// Reads one global of a SavedVariables file. The others, megabytes for an active
/// guild, are only passed over: whatever they hold, the wanted one is read.
pub fn global(source: &[u8], name: &str) -> Result<Option<Value>> {
    let mut reader = Reader { source, at: 0 };
    let mut found = None;
    loop {
        reader.space()?;
        if reader.at >= source.len() {
            return Ok(found);
        }
        let key = reader.word().ok_or_else(|| reader.error("atteso un nome"))?;
        reader.space()?;
        reader.expect(b'=')?;
        if key == name {
            found = Some(reader.value(0)?);
        } else {
            reader.skip()?;
        }
        reader.space()?;
        reader.accept(b';');
    }
}

/// A quoted Lua string holding exactly `text`.
pub fn quote(text: &str) -> String {
    let mut result = String::with_capacity(text.len() + 2);
    result.push('"');
    for c in text.chars() {
        match c {
            '"' | '\\' => {
                result.push('\\');
                result.push(c);
            }
            c if (c as u32) < 0x20 || c as u32 == 0x7F => {
                result.push_str(&format!("\\{:03}", c as u32));
            }
            c => result.push(c),
        }
    }
    result.push('"');
    result
}

struct Reader<'a> {
    source: &'a [u8],
    at: usize,
}

impl Reader<'_> {
    fn error(&self, what: &str) -> String {
        format!("File dell'addon non leggibile: {what} alla posizione {}", self.at)
    }

    fn peek(&self) -> Option<u8> {
        self.source.get(self.at).copied()
    }

    fn accept(&mut self, byte: u8) -> bool {
        let found = self.peek() == Some(byte);
        self.at += found as usize;
        found
    }

    fn expect(&mut self, byte: u8) -> Result<()> {
        if self.accept(byte) {
            Ok(())
        } else {
            Err(self.error(&format!("atteso «{}»", byte as char)))
        }
    }

    fn space(&mut self) -> Result<()> {
        loop {
            while self.peek().is_some_and(|b| b.is_ascii_whitespace()) {
                self.at += 1;
            }
            if !self.source[self.at..].starts_with(b"--") {
                return Ok(());
            }
            if self.source[self.at..].starts_with(b"--[[") {
                return Err(self.error("commento lungo"));
            }
            while self.peek().is_some_and(|b| b != b'\n') {
                self.at += 1;
            }
        }
    }

    fn word(&mut self) -> Option<String> {
        let start = self.at;
        while self.peek().is_some_and(|b| b.is_ascii_alphanumeric() || b == b'_') {
            self.at += 1;
        }
        let word = &self.source[start..self.at];
        (!word.is_empty() && !word[0].is_ascii_digit())
            .then(|| String::from_utf8_lossy(word).into_owned())
    }

    fn value(&mut self, depth: usize) -> Result<Value> {
        self.space()?;
        match self.peek() {
            Some(b'{') => self.table(depth),
            Some(b'"') => self.string().map(Value::Text),
            Some(b) if b == b'-' || b == b'.' || b.is_ascii_digit() => self.number(),
            _ => match self.word().as_deref() {
                Some("true") => Ok(Value::Bool(true)),
                Some("false") => Ok(Value::Bool(false)),
                Some("nil") => Ok(Value::Nil),
                _ => Err(self.error("valore sconosciuto")),
            },
        }
    }

    /// Goes past a value: a word, a text, or a table with all that is inside.
    fn skip(&mut self) -> Result<()> {
        let mut depth = 0;
        loop {
            self.space()?;
            let first = self.peek().ok_or_else(|| self.error("valore non chiuso"))?;
            self.at += 1;
            match first {
                b'{' => depth += 1,
                b'}' if depth > 0 => depth -= 1,
                b'"' => loop {
                    let byte = self.peek().ok_or_else(|| self.error("testo non chiuso"))?;
                    self.at += if byte == b'\\' { 2 } else { 1 };
                    if byte == b'"' {
                        break;
                    }
                },
                _ => {
                    while self.peek().is_some_and(|b| !b.is_ascii_whitespace() && !b"{}\";".contains(&b)) {
                        self.at += 1;
                    }
                }
            }
            if depth == 0 {
                return Ok(());
            }
        }
    }

    fn number(&mut self) -> Result<Value> {
        let start = self.at;
        while self
            .peek()
            .is_some_and(|b| b.is_ascii_alphanumeric() || matches!(b, b'-' | b'+' | b'.' | b'#'))
        {
            self.at += 1;
        }
        let text = String::from_utf8_lossy(&self.source[start..self.at]).into_owned();
        if let Ok(number) = text.parse() {
            return Ok(Value::Number(number));
        }
        // The client writes infinities and invalid numbers as `1.#INF` or `-1.#IND`.
        if text.contains('#') {
            return Ok(Value::Nil);
        }
        Err(self.error("numero non valido"))
    }

    fn string(&mut self) -> Result<String> {
        self.expect(b'"')?;
        let mut bytes = Vec::new();
        loop {
            let byte = self.peek().ok_or_else(|| self.error("testo non chiuso"))?;
            self.at += 1;
            match byte {
                b'"' => return Ok(String::from_utf8_lossy(&bytes).into_owned()),
                b'\\' => {
                    let escaped = self.peek().ok_or_else(|| self.error("testo non chiuso"))?;
                    self.at += 1;
                    match escaped {
                        b'n' => bytes.push(b'\n'),
                        b'r' => bytes.push(b'\r'),
                        b't' => bytes.push(b'\t'),
                        b'0'..=b'9' => {
                            let mut code = u32::from(escaped - b'0');
                            for _ in 0..2 {
                                match self.peek() {
                                    Some(digit) if digit.is_ascii_digit() => {
                                        code = code * 10 + u32::from(digit - b'0');
                                        self.at += 1;
                                    }
                                    _ => break,
                                }
                            }
                            bytes.push(u8::try_from(code).map_err(|_| self.error("carattere non valido"))?);
                        }
                        other => bytes.push(other),
                    }
                }
                other => bytes.push(other),
            }
        }
    }

    fn table(&mut self, depth: usize) -> Result<Value> {
        if depth >= DEEPEST {
            return Err(self.error("troppi livelli"));
        }
        self.expect(b'{')?;
        let mut rows = Vec::new();
        let mut position = 0.0;
        loop {
            self.space()?;
            if self.accept(b'}') {
                return Ok(Value::Table(rows));
            }
            if self.accept(b'[') {
                let key = self.value(depth + 1)?;
                self.space()?;
                self.expect(b']')?;
                self.space()?;
                self.expect(b'=')?;
                rows.push((key, self.value(depth + 1)?));
            } else {
                let start = self.at;
                let name = self.word();
                self.space()?;
                if name.is_some() && self.accept(b'=') {
                    rows.push((Value::Text(name.unwrap_or_default()), self.value(depth + 1)?));
                } else {
                    self.at = start;
                    position += 1.0;
                    rows.push((Value::Number(position), self.value(depth + 1)?));
                }
            }
            self.space()?;
            if !self.accept(b',') && !self.accept(b';') {
                self.space()?;
                self.expect(b'}')?;
                return Ok(Value::Table(rows));
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_the_layout_the_client_writes() {
        let source = b"\nViperiumDB = {\n\t[\"a\"] = 1.#INF,\n\t[\"deep\"] = { { 1, 2 }, -- [1]\n\t},\n}\nViperiumExport = {\n\
            [\"title\"] = \"Dico \\\"ciao\\\"\\nqui \\195\\168\",\n[\"on\"] = true,\n[\"rows\"] = {\n\"x\", -- [1]\nnil, -- [2]\n-3.5,\n},\n}\n";
        let value = global(source, "ViperiumExport").unwrap().unwrap();
        assert_eq!(value.get("title").unwrap().text(), Some("Dico \"ciao\"\nqui è"));
        assert_eq!(value.get("on"), Some(&Value::Bool(true)));
        let rows: Vec<_> = value.get("rows").unwrap().values().cloned().collect();
        assert_eq!(rows, [Value::Text("x".into()), Value::Nil, Value::Number(-3.5)]);
        assert_eq!(global(source, "Altro").unwrap(), None);
    }

    #[test]
    fn other_globals_do_not_matter() {
        let wanted = "ViperiumExport = { 1 }";
        for other in [
            "A = 5",
            "A = -nan(ind);",
            "A = nil -- [1]",
            r#"A = "} \" { \\""#,
            r#"A = { ["}"] = inf, { 1; 2 }, "\\", -- [1]
            [3] = { -1.#IND, "\"{" }, }"#,
            "A = {}",
        ] {
            for source in [format!("{other}\n{wanted}\n"), format!("{wanted}\n{other}\n")] {
                let value = global(source.as_bytes(), "ViperiumExport").unwrap().unwrap();
                assert_eq!(value.values().count(), 1, "{source}");
            }
        }
        // Cut in the middle: nothing is read, also when the wanted one is whole.
        for other in ["A = { 1, { 2 }", "A = \"x", "A = \"x\\"] {
            assert!(global(format!("{wanted}\n{other}").as_bytes(), "ViperiumExport").is_err(), "{other}");
        }
    }

    #[test]
    fn refuses_code_and_broken_files() {
        for source in ["A = os.exit()", "A = {", "A = \"x", "A = { [1] 2 }", "print(1)", "A = 1..2"] {
            assert!(global(source.as_bytes(), "A").is_err(), "{source}");
        }
        let deep = format!("A = {}{}", "{".repeat(5000), "}".repeat(5000));
        assert!(global(deep.as_bytes(), "A").is_err());
    }

    #[test]
    fn a_quoted_text_reads_back_the_same() {
        let text = "a\"b\\c\n\u{7}9 è ]] -- fine";
        let source = format!("A = {}", quote(text));
        assert_eq!(global(source.as_bytes(), "A").unwrap().unwrap().text(), Some(text));
        assert!(!quote(text).contains('\n'));
    }
}
