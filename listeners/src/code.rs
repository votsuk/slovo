//! The code that people scan with the camera of their phone.

use qrcodegen::{QrCode, QrCodeEcc};

/// Its rows, with `1` for every dark square, and without the empty edge that it needs around it.
pub fn rows(address: &str) -> Vec<String> {
    // An address is far shorter than what fits.
    let Ok(code) = QrCode::encode_text(address, QrCodeEcc::Medium) else {
        return Vec::new();
    };
    let dark = |x, y| if code.get_module(x, y) { '1' } else { '0' };
    (0..code.size())
        .map(|y| (0..code.size()).map(|x| dark(x, y)).collect())
        .collect()
}

/// A page to print and hang up.
pub fn poster(address: &str) -> String {
    let rows = rows(address);
    let size = rows.len() + 8;
    let squares: String = rows
        .iter()
        .enumerate()
        .flat_map(|(y, row)| row.match_indices('1').map(move |(x, _)| (x, y)))
        .map(|(x, y)| format!("M{} {}h1v1h-1z", x + 4, y + 4))
        .collect();
    include_str!("poster.html")
        .replace("SIZE", &size.to_string())
        .replace("SQUARES", &squares)
        .replace("ADDRESS", address.trim_start_matches("https://"))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_code_is_square_and_on_the_poster() {
        let address = "https://slovo.abcdefghijkl.opentunnel.xyz";
        let rows = rows(address);
        assert!(rows.len() > 20 && rows.iter().all(|row| row.len() == rows.len()));
        // The corner that every such code has.
        assert!(rows[0].starts_with("11111110") && rows[1].starts_with("10000010"));
        let poster = poster(address);
        assert!(poster.contains(">slovo.abcdefghijkl.opentunnel.xyz<"));
        let dark: usize = rows.iter().map(|row| row.matches('1').count()).sum();
        assert_eq!(poster.matches("h1v1h-1z").count(), dark);
        for name in ["SIZE", "SQUARES", "ADDRESS"] {
            assert!(!poster.contains(name));
        }
    }
}
