//! Game catalog parser, hardware/DOS/AI enums, and cross-platform host tool discovery
//! (Windows + macOS/Linux) matching macOS `Catalog.swift` and `PackModel.swift`.

use serde::{Deserialize, Serialize};
use std::collections::{HashMap, HashSet};
use std::env;
use std::fs;
use std::path::{Path, PathBuf};

#[derive(Clone, Debug)]
pub struct Game {
    pub title: String,
    pub dosname: String,
    pub display_name: String,
    pub year: Option<String>,
    pub genres: Vec<String>,
    pub has_cd: bool,
    pub is_favorite: bool,
    pub community_rank: Option<usize>,
    pub in_top300_pack: bool,
    pub playlists: HashSet<String>,
    pub search_title_lower: String,
    pub search_dosname_lower: String,
    pub search_genres_lower: Vec<String>,
    pub ai_cache_slug: String,
}

impl Game {
    pub fn new(
        title: String,
        dosname: String,
        genres: Vec<String>,
        has_cd: bool,
        year_override: Option<String>,
        is_favorite: bool,
        community_rank: Option<usize>,
        in_top300_pack: bool,
        playlists: HashSet<String>,
    ) -> Self {
        let (display_name, parsed_year) = split_title_and_year(&title);
        let year = parsed_year.or(year_override);
        let search_title_lower = title.to_lowercase();
        let search_dosname_lower = dosname.to_lowercase();
        let search_genres_lower = genres.iter().map(|g| g.to_lowercase()).collect();
        let ai_cache_slug = compute_ai_cache_slug(&title, &dosname);
        Self {
            title,
            dosname,
            display_name,
            year,
            genres,
            has_cd,
            is_favorite,
            community_rank,
            in_top300_pack,
            playlists,
            search_title_lower,
            search_dosname_lower,
            search_genres_lower,
            ai_cache_slug,
        }
    }
}

pub fn split_title_and_year(title: &str) -> (String, Option<String>) {
    if title.ends_with(')') {
        if let Some(open) = title.rfind('(') {
            let candidate = &title[open + 1..title.len() - 1];
            if candidate.len() == 4 && candidate.chars().all(|c| c.is_ascii_digit()) {
                let name = title[..open].trim();
                let final_name = if name.is_empty() { title } else { name };
                return (final_name.to_string(), Some(candidate.to_string()));
            }
        }
    }
    (title.to_string(), None)
}

/// Matches `ansi_studio._game_slug` on disk so AI ANSI cache checks are O(1).
pub fn compute_ai_cache_slug(title: &str, dosname: &str) -> String {
    let raw = if dosname.trim().is_empty() { title } else { dosname };
    let lower = raw.trim().to_lowercase();
    let mut slug = String::with_capacity(lower.len().min(64));
    let mut prev_us = false;
    for ch in lower.chars() {
        if ch.is_ascii_alphanumeric() {
            slug.push(ch);
            prev_us = false;
        } else if !prev_us && !slug.is_empty() {
            slug.push('_');
            prev_us = true;
        }
    }
    while slug.ends_with('_') {
        slug.pop();
    }
    if slug.is_empty() {
        slug.push_str("game");
    }
    if slug.len() > 64 {
        slug.truncate(64);
    }
    slug
}

struct MetaEntry {
    genres: Vec<String>,
    has_cd: bool,
    year: Option<String>,
    is_favorite: bool,
    community_rank: Option<usize>,
    in_top300_pack: bool,
    playlists: HashSet<String>,
}

fn load_metadata(csv_path: &Path, tsv_name: &str) -> HashMap<String, MetaEntry> {
    let mut map = HashMap::with_capacity(8000);
    let meta_path = csv_path.with_file_name(tsv_name);
    let Ok(text) = fs::read_to_string(&meta_path) else {
        return map;
    };
    for (idx, line) in text.lines().enumerate() {
        if idx == 0 && line.starts_with("dosname\t") {
            continue;
        }
        let cols: Vec<&str> = line.split('\t').collect();
        if cols.len() < 3 {
            continue;
        }
        let key = cols[0].trim().to_lowercase();
        if key.is_empty() {
            continue;
        }
        let genres: Vec<String> = cols[1]
            .split('|')
            .map(|s| s.trim().to_string())
            .filter(|s| !s.is_empty())
            .collect();
        let has_cd = cols[2].trim() == "1";
        let year = cols
            .get(3)
            .map(|s| s.trim())
            .filter(|s| s.len() == 4 && s.chars().all(|c| c.is_ascii_digit()))
            .map(|s| s.to_string());
        let is_favorite = cols.get(4).map(|s| s.trim() == "1").unwrap_or(false);
        let community_rank = cols.get(5).and_then(|s| s.trim().parse::<usize>().ok());
        let in_top300_pack = cols.get(7).map(|s| s.trim() == "1").unwrap_or(false);
        let playlists: HashSet<String> = cols
            .get(8)
            .map(|s| {
                s.split('|')
                    .map(|p| p.trim().to_lowercase())
                    .filter(|p| !p.is_empty())
                    .collect()
            })
            .unwrap_or_default();
        map.insert(
            key,
            MetaEntry {
                genres,
                has_cd,
                year,
                is_favorite,
                community_rank,
                in_top300_pack,
                playlists,
            },
        );
    }
    map
}

#[allow(dead_code)]
pub fn load_catalog(csv_path: &Path) -> Vec<Game> {
    load_catalog_with_meta(csv_path, "eXoDOSv6_metadata.tsv")
}

pub fn load_catalog_with_meta(csv_path: &Path, metadata_tsv_name: &str) -> Vec<Game> {
    let Ok(bytes) = fs::read(csv_path) else {
        return Vec::new();
    };
    let text = String::from_utf8_lossy(&bytes);
    let meta = load_metadata(csv_path, metadata_tsv_name);
    let mut games = Vec::with_capacity(8000);
    let mut seen: HashSet<String> = HashSet::with_capacity(8000);

    for raw in text.lines() {
        let line = raw.trim();
        if line.is_empty() || line.starts_with('#') {
            continue;
        }
        let mut parts = line.splitn(2, ';');
        let title = parts.next().unwrap_or("").trim();
        if title.is_empty() || !seen.insert(title.to_string()) {
            continue;
        }
        let dosname = parts.next().unwrap_or("").trim();
        let m = meta.get(&dosname.to_lowercase());
        games.push(Game::new(
            title.to_string(),
            dosname.to_string(),
            m.map(|e| e.genres.clone()).unwrap_or_default(),
            m.map(|e| e.has_cd).unwrap_or(false),
            m.and_then(|e| e.year.clone()),
            m.map(|e| e.is_favorite).unwrap_or(false),
            m.and_then(|e| e.community_rank),
            m.map(|e| e.in_top300_pack).unwrap_or(false),
            m.map(|e| e.playlists.clone()).unwrap_or_default(),
        ));
    }

    games.sort_by(|a, b| a.search_title_lower.cmp(&b.search_title_lower));
    games
}

// ============================================================================
// Enums matching macOS SwiftUI app 1:1
// ============================================================================

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub enum CollectionMode {
    #[default]
    #[serde(rename = "exodos")]
    ExoDos,
    #[serde(rename = "exowin3x")]
    ExoWin3x,
}

impl CollectionMode {
    pub fn raw(self) -> &'static str {
        match self {
            Self::ExoDos => "exodos",
            Self::ExoWin3x => "exowin3x",
        }
    }

    pub fn csv_filename(self) -> &'static str {
        match self {
            Self::ExoDos => "eXoDOSv6.csv",
            Self::ExoWin3x => "eXoWin3xv2.csv",
        }
    }

    pub fn metadata_tsv_filename(self) -> &'static str {
        match self {
            Self::ExoDos => "eXoDOSv6_metadata.tsv",
            Self::ExoWin3x => "eXoWin3xv2_metadata.tsv",
        }
    }

    pub fn platform_arg(self) -> &'static str {
        match self {
            Self::ExoDos => "dos",
            Self::ExoWin3x => "win3x",
        }
    }
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub enum OutputFormat {
    #[default]
    #[serde(rename = "vhd")]
    Vhd,
    #[serde(rename = "direct_zip")]
    DirectZip,
}

impl OutputFormat {
    pub fn raw(self) -> &'static str {
        match self {
            Self::Vhd => "vhd",
            Self::DirectZip => "direct_zip",
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum DirectZipCachePreset {
    Gb16,
    Gb32,
    Gb64,
    Gb128,
}

impl DirectZipCachePreset {
    pub const ALL: [DirectZipCachePreset; 4] = [Self::Gb16, Self::Gb32, Self::Gb64, Self::Gb128];

    pub fn gb(self) -> u32 {
        match self {
            Self::Gb16 => 16,
            Self::Gb32 => 32,
            Self::Gb64 => 64,
            Self::Gb128 => 128,
        }
    }

    pub fn from_gb(gb: u32) -> Self {
        match gb {
            16 => Self::Gb16,
            64 => Self::Gb64,
            128 => Self::Gb128,
            _ => Self::Gb32,
        }
    }

    pub fn title(self) -> &'static str {
        match self {
            Self::Gb16 => "16 GB (Small SD Card)",
            Self::Gb32 => "32 GB (Recommended)",
            Self::Gb64 => "64 GB (Large SD Card)",
            Self::Gb128 => "128 GB (Multi-CD Heavy)",
        }
    }
}

#[derive(Clone, Debug)]
pub struct DirectZipEstimate {
    pub matched_count: usize,
    pub missing_count: usize,
    pub oversized_fat32_count: usize,
    pub total_zip_bytes: u64,
    pub already_present_count: usize,
    pub bytes_to_copy: u64,
    pub cache_gb: u32,
    pub recommended_total_bytes: u64,
    pub dest_mode: String,
    pub dest_games_dir: String,
    pub dest_free_bytes: Option<u64>,
    pub fits_copy: bool,
    pub fits_with_cache: bool,
}

impl DirectZipEstimate {
    pub fn is_direct_sd_target(&self) -> bool {
        self.dest_mode != "staging_folder"
    }
}

pub fn format_bytes(bytes: u64) -> String {
    let mut n = bytes as f64;
    for unit in ["B", "KB", "MB", "GB", "TB"] {
        if n < 1024.0 || unit == "TB" {
            return if unit == "B" || unit == "KB" {
                format!("{} {unit}", n.round() as u64)
            } else {
                format!("{n:.2} {unit}")
            };
        }
        n /= 1024.0;
    }
    format!("{n:.2} TB")
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Win3xStarterPackPreset {
    Win31Classics10,
    CdShowcase,
    Top25Win3x,
    Top100Verified,
}

impl Win3xStarterPackPreset {
    pub const ALL: [Win3xStarterPackPreset; 4] = [
        Self::Win31Classics10,
        Self::CdShowcase,
        Self::Top25Win3x,
        Self::Top100Verified,
    ];

    pub fn label(self) -> &'static str {
        match self {
            Self::Win31Classics10 => "Win3.1 Classics (10)",
            Self::CdShowcase => "CD-ROM Showcase (10)",
            Self::Top25Win3x => "Top 25 Win3.1",
            Self::Top100Verified => "Top 100 Verified",
        }
    }

    pub fn pack_name(self) -> &'static str {
        match self {
            Self::Win31Classics10 => "Win3x_Classics_10",
            Self::CdShowcase => "Win3x_CD_Showcase",
            Self::Top25Win3x => "Win3x_Top_25",
            Self::Top100Verified => "eXoWin3x_Top100",
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Win3xStreamVhdSize {
    Auto,
    Gb4,
    Gb8,
    Gb16,
    Gb24,
}

impl Win3xStreamVhdSize {
    pub const ALL: [Win3xStreamVhdSize; 5] = [
        Self::Auto,
        Self::Gb4,
        Self::Gb8,
        Self::Gb16,
        Self::Gb24,
    ];

    pub fn mb(self) -> u32 {
        match self {
            Self::Auto => 0,
            Self::Gb4 => 4096,
            Self::Gb8 => 8192,
            Self::Gb16 => 16384,
            Self::Gb24 => 24576,
        }
    }

    pub fn from_mb(mb: u32) -> Self {
        match mb {
            4096 => Self::Gb4,
            8192 => Self::Gb8,
            16384 => Self::Gb16,
            24576 => Self::Gb24,
            _ => Self::Auto,
        }
    }

    pub fn title(self) -> &'static str {
        match self {
            Self::Auto => "Auto-size Standard VHD (Recommended)",
            Self::Gb4 => "4 GB Streaming FAT32 VHD",
            Self::Gb8 => "8 GB Streaming FAT32 VHD",
            Self::Gb16 => "16 GB Streaming FAT32 VHD",
            Self::Gb24 => "24 GB Streaming FAT32 VHD (Full Collection)",
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub enum TargetCore {
    #[serde(rename = "ao486")]
    MisterAO486,
    #[serde(rename = "pcxt")]
    MisterPCXT,
    #[serde(rename = "picomem")]
    PicoMEM,
    #[serde(rename = "picogus")]
    PicoGUS,
    #[serde(rename = "picoide")]
    PicoIDE,
}

impl TargetCore {
    pub const ALL: [TargetCore; 5] = [
        TargetCore::MisterAO486,
        TargetCore::MisterPCXT,
        TargetCore::PicoMEM,
        TargetCore::PicoGUS,
        TargetCore::PicoIDE,
    ];

    pub fn title(self) -> &'static str {
        match self {
            Self::MisterAO486 => "MiSTer FPGA — AO486 Core",
            Self::MisterPCXT => "MiSTer FPGA — PCXT Core (8088)",
            Self::PicoMEM => "Retro PC — PicoMEM",
            Self::PicoGUS => "Retro PC — PicoGUS",
            Self::PicoIDE => "Retro PC — PicoIDE / ZuluIDE",
        }
    }

    pub fn short_label(self) -> &'static str {
        match self {
            Self::MisterAO486 => "MiSTer AO486",
            Self::MisterPCXT => "MiSTer PCXT",
            Self::PicoMEM => "PicoMEM",
            Self::PicoGUS => "PicoGUS",
            Self::PicoIDE => "PicoIDE / ZuluIDE",
        }
    }

    pub fn subtitle(self) -> &'static str {
        match self {
            Self::MisterAO486 => {
                "486-class MiSTer core. External cd/ and floppy/ via IMGTRY/IMGSET, Sound Blaster 16 (IRQ 7), and mt32-pi MIDI."
            }
            Self::MisterPCXT => {
                "8088/XT-class MiSTer core for early 1980s DOS titles. Disables 386+ QEMM; pair with MS-DOS 6.22 or FreeDOS."
            }
            Self::PicoMEM => {
                "ISA PicoMEM expansion card. Uses PMINIT audio init and BIOS-attached VHD/IMG disks."
            }
            Self::PicoGUS => {
                "ISA PicoGUS sound & CD card. Adds CDMKE.SYS + MSCDEX, PGUSINIT, and PGUSCD USB CD mounting."
            }
            Self::PicoIDE => {
                "IDE optical/storage emulator (PicoIDE / ZuluIDE). Adds CDMKE.SYS + MSCDEX and CD image helpers for real retro PCs."
            }
        }
    }

    pub fn recipe_target(self) -> &'static str {
        match self {
            Self::MisterAO486 | Self::MisterPCXT => "mister",
            Self::PicoMEM => "picomem",
            Self::PicoGUS => "picogus",
            Self::PicoIDE => "picoide",
        }
    }

    pub fn install_hint(self) -> &'static str {
        match self {
            Self::MisterAO486 => {
                "Copy the .vhd file and any cd/ or floppy/ folder to /media/fat/games/AO486/ on your MiSTer SD card."
            }
            Self::MisterPCXT => {
                "Copy the .vhd and any floppy/ folder to /media/fat/games/PCXT/ on your MiSTer SD card."
            }
            Self::PicoMEM => {
                "Copy the .vhd onto your PicoMEM microSD card and mount it as HDD0 in PicoMEM BIOS setup."
            }
            Self::PicoGUS => {
                "Attach the .vhd to your retro PC storage and copy any cd/ images to the root of your PicoGUS FAT32 USB drive."
            }
            Self::PicoIDE => {
                "Attach the .vhd to your retro PC and copy any cd/ images to your PicoIDE or ZuluIDE FAT32 SD card."
            }
        }
    }

    pub fn supports_386_memory_managers(self) -> bool {
        self != Self::MisterPCXT
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub enum DosBase {
    #[serde(rename = "msdos71")]
    MsDos71,
    #[serde(rename = "freedos")]
    FreeDos,
    #[serde(rename = "msdos622")]
    MsDos622,
}

impl DosBase {
    pub const ALL: [DosBase; 3] = [Self::MsDos71, Self::FreeDos, Self::MsDos622];

    pub fn raw(self) -> &'static str {
        match self {
            Self::MsDos71 => "msdos71",
            Self::FreeDos => "freedos",
            Self::MsDos622 => "msdos622",
        }
    }

    pub fn menu_title(self) -> &'static str {
        match self {
            Self::MsDos71 => "MS-DOS 7.1 (Win95 OSR2 · FAT32)",
            Self::FreeDos => "FreeDOS (Built-in · FAT32)",
            Self::MsDos622 => "MS-DOS 6.22 (FAT16 · <= 1.9 GB)",
        }
    }

    pub fn short_label(self) -> &'static str {
        match self {
            Self::MsDos71 => "MS-DOS 7.1",
            Self::FreeDos => "FreeDOS",
            Self::MsDos622 => "MS-DOS 6.22 (<= 1.9 GB)",
        }
    }

    pub fn note(self) -> &'static str {
        match self {
            Self::MsDos71 => {
                "Best game compatibility with FAT32 (no 2 GB VHD cap). Requires your Win95 OSR2 Boot.img."
            }
            Self::FreeDos => {
                "Built-in open-source DOS with FAT32 support — ready to test immediately with no floppy needed."
            }
            Self::MsDos622 => {
                "Classic MS-DOS 6.22. Limited to FAT16 (~1.9 GB max VHD size; best for single or small packs)."
            }
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub enum AudioMode {
    #[serde(rename = "sb")]
    SoundBlaster,
    #[serde(rename = "gus")]
    Gus,
}

impl AudioMode {
    pub const ALL: [AudioMode; 2] = [Self::SoundBlaster, Self::Gus];

    pub fn raw(self) -> &'static str {
        match self {
            Self::SoundBlaster => "sb",
            Self::Gus => "gus",
        }
    }

    pub fn title(self) -> &'static str {
        match self {
            Self::SoundBlaster => "Sound Blaster 16 (A220 I7 D1 H5)",
            Self::Gus => "Gravis UltraSound (GUS / PicoGUS)",
        }
    }

    pub fn short_label(self) -> &'static str {
        match self {
            Self::SoundBlaster => "Sound Blaster 16",
            Self::Gus => "Gravis UltraSound",
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub enum SingleGameLaunchMode {
    #[serde(rename = "auto")]
    Direct,
    #[serde(rename = "mymenu")]
    MyMenu,
}

impl SingleGameLaunchMode {
    pub const ALL: [SingleGameLaunchMode; 2] = [Self::Direct, Self::MyMenu];

    pub fn title(self) -> &'static str {
        match self {
            Self::Direct => "Boot straight into game (keep sound menu)",
            Self::MyMenu => "Always boot MyMenu (even for 1 game)",
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub enum ReadmePreviewStyle {
    #[serde(rename = "art")]
    Art,
    #[serde(rename = "metadata")]
    Metadata,
}

impl ReadmePreviewStyle {
    pub fn raw(self) -> &'static str {
        match self {
            Self::Art => "art",
            Self::Metadata => "metadata",
        }
    }

    pub fn title(self) -> &'static str {
        match self {
            Self::Art => "90s ANSI Art",
            Self::Metadata => "Metadata Card",
        }
    }

    pub fn short_label(self) -> &'static str {
        match self {
            Self::Art => "Art Preview",
            Self::Metadata => "Metadata Preview",
        }
    }

    pub fn summary(self) -> &'static str {
        match self {
            Self::Art => {
                "1990s TheDraw (.TDF) typography + layered DOS VGA ANSI scenes in README.ANS (full metadata in README2.ANS)."
            }
            Self::Metadata => {
                "Structured title, year, developer, genre & synopsis in README.ANS (90s ANSI art in README2.ANS)."
            }
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum CuratedListFilter {
    All,
    ExodosFavorites,
    CommunityTop300,
    CommunityTop500,
    MisterTop300,
    Mt32,
    Sc55,
    Gus,
    Glide3dfx,
    QualityFreeware,
}

impl CuratedListFilter {
    pub const ALL: [CuratedListFilter; 10] = [
        Self::All,
        Self::ExodosFavorites,
        Self::CommunityTop300,
        Self::CommunityTop500,
        Self::MisterTop300,
        Self::Mt32,
        Self::Sc55,
        Self::Gus,
        Self::Glide3dfx,
        Self::QualityFreeware,
    ];

    pub fn menu_title(self) -> &'static str {
        match self {
            Self::All => "All Games",
            Self::ExodosFavorites => "eXoDOS Favorites",
            Self::CommunityTop300 => "Community Top 300",
            Self::CommunityTop500 => "Community Top 500",
            Self::MisterTop300 => "Top 300 Packlist",
            Self::Mt32 => "Roland MT-32",
            Self::Sc55 => "Roland Sound Canvas",
            Self::Gus => "Gravis Ultrasound (GUS)",
            Self::Glide3dfx => "3dfx Voodoo",
            Self::QualityFreeware => "Quality Freeware",
        }
    }

    pub fn pill_title(self) -> &'static str {
        match self {
            Self::All => "Top",
            Self::ExodosFavorites => "Favorites",
            Self::CommunityTop300 => "Top 300",
            Self::CommunityTop500 => "Top 500",
            Self::MisterTop300 => "Pack 300",
            Self::Mt32 => "MT-32",
            Self::Sc55 => "SC-55",
            Self::Gus => "GUS",
            Self::Glide3dfx => "3dfx",
            Self::QualityFreeware => "Freeware",
        }
    }

    pub fn is_ranked(self) -> bool {
        matches!(self, Self::CommunityTop300 | Self::CommunityTop500)
    }

    pub fn matches(self, g: &Game) -> bool {
        match self {
            Self::All => true,
            Self::ExodosFavorites => g.is_favorite,
            Self::CommunityTop300 => g.community_rank.map(|r| r <= 300).unwrap_or(false),
            Self::CommunityTop500 => g.community_rank.map(|r| r <= 500).unwrap_or(false),
            Self::MisterTop300 => g.in_top300_pack,
            Self::Mt32 => g.playlists.contains("mt32"),
            Self::Sc55 => g.playlists.contains("sc55"),
            Self::Gus => g.playlists.contains("gus"),
            Self::Glide3dfx => g.playlists.contains("3dfx"),
            Self::QualityFreeware => g.playlists.contains("freeware"),
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum CdFilterMode {
    All,
    CdOnly,
    NoCd,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum StarterPackPreset {
    DosClassics10,
    LucasArts,
    IdShooters,
    Top25Community,
}

impl StarterPackPreset {
    pub const ALL: [StarterPackPreset; 4] = [
        Self::DosClassics10,
        Self::LucasArts,
        Self::IdShooters,
        Self::Top25Community,
    ];

    pub fn label(self) -> &'static str {
        match self {
            Self::DosClassics10 => "DOS Classics (10)",
            Self::LucasArts => "LucasArts Adventures",
            Self::IdShooters => "id Software Shooters",
            Self::Top25Community => "Top 25 Community",
        }
    }

    pub fn pack_name(self) -> &'static str {
        match self {
            Self::DosClassics10 => "DOS_Classics_Sampler",
            Self::LucasArts => "LucasArts_Adventures",
            Self::IdShooters => "id_Software_Shooters",
            Self::Top25Community => "Top_25_Community",
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub enum AiAnsiProvider {
    #[serde(rename = "off")]
    Off,
    #[serde(rename = "agy")]
    AntigravityCli,
    #[serde(rename = "gemini")]
    Gemini,
    #[serde(rename = "openai")]
    LocalOpenAi,
}

impl AiAnsiProvider {
    pub const ALL: [AiAnsiProvider; 4] = [
        Self::Off,
        Self::AntigravityCli,
        Self::Gemini,
        Self::LocalOpenAi,
    ];

    pub fn raw(self) -> &'static str {
        match self {
            Self::Off => "off",
            Self::AntigravityCli => "agy",
            Self::Gemini => "gemini",
            Self::LocalOpenAi => "openai",
        }
    }

    pub fn title(self) -> &'static str {
        match self {
            Self::Off => "Off (90s TheDraw Studio)",
            Self::AntigravityCli => "Antigravity CLI (Subscription · Nano Banana)",
            Self::Gemini => "Gemini API (API Key)",
            Self::LocalOpenAi => "Local LLM (Ollama / LM Studio)",
        }
    }

    pub fn short_title(self) -> &'static str {
        match self {
            Self::Off => "Off",
            Self::AntigravityCli => "Antigravity CLI",
            Self::Gemini => "Gemini API",
            Self::LocalOpenAi => "Local LLM",
        }
    }

    pub fn default_model(self) -> &'static str {
        match self {
            Self::Off => "",
            Self::AntigravityCli => "gemini-4-neon-high",
            Self::Gemini => "gemini-3-pro-image",
            Self::LocalOpenAi => "qwen2.5-coder:14b",
        }
    }

    pub fn preset_models(self) -> &'static [(&'static str, &'static str)] {
        match self {
            Self::Off => &[],
            Self::AntigravityCli => &[
                ("gemini-4-neon-high", "Nano Banana via Gemini 4 Neon (High · Recommended)"),
                ("gemini-4-hydrogen-low", "Nano Banana via Gemini 4 Hydrogen (Fast)"),
                ("gemini-4-neon-low", "Nano Banana via Gemini 4 Neon (Low)"),
                ("gemini-4-carbon-medium", "Nano Banana via Gemini 4 Carbon (Medium)"),
            ],
            Self::Gemini => &[
                ("gemini-3-pro-image", "Gemini 3 Pro Image (Best Art · Box-Art Guided · Paid)"),
                ("gemini-nano-banana-3", "Nano Banana 3 (Best Art · Box-Art Guided · Paid)"),
                ("gemini-3.1-flash-image", "Gemini 3.1 Flash Image (Fast Box-Art Guided · Paid)"),
                ("gemini-4-hydrogen", "Gemini 4 Hydrogen (Box-Art Multimodal · Free)"),
                ("gemini-3.5-flash", "Gemini 3.5 Flash (Box-Art Multimodal · Free)"),
                ("gemini-3-flash-preview", "Gemini 3 Flash (Fast ~2s · Free)"),
            ],
            Self::LocalOpenAi => &[
                ("qwen2.5-coder:14b", "qwen2.5-coder:14b (Ollama)"),
                ("llama3.3:latest", "llama3.3:latest (Ollama)"),
                ("gemma3:12b", "gemma3:12b (Ollama)"),
            ],
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub enum AiAnsiLayout {
    #[serde(rename = "full80")]
    Full80,
    #[serde(rename = "split40")]
    Split40,
}

impl AiAnsiLayout {
    pub const ALL: [AiAnsiLayout; 2] = [Self::Full80, Self::Split40];

    pub fn raw(self) -> &'static str {
        match self {
            Self::Full80 => "full80",
            Self::Split40 => "split40",
        }
    }

    pub fn title(self) -> &'static str {
        match self {
            Self::Full80 => "Full 80x25 Poster (Recommended)",
            Self::Split40 => "Split 40x25 Art + Dossier",
        }
    }

    pub fn short_label(self) -> &'static str {
        match self {
            Self::Full80 => "80x25",
            Self::Split40 => "40x25",
        }
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub enum AiAnsiTitleStyle {
    #[serde(rename = "thedraw")]
    TheDraw,
    #[serde(rename = "integrated")]
    Integrated,
}

impl AiAnsiTitleStyle {
    pub const ALL: [AiAnsiTitleStyle; 2] = [Self::TheDraw, Self::Integrated];

    pub fn raw(self) -> &'static str {
        match self {
            Self::TheDraw => "thedraw",
            Self::Integrated => "integrated",
        }
    }

    pub fn title(self) -> &'static str {
        match self {
            Self::TheDraw => "1990s TheDraw (.TDF) · Maximized & Art-Matched (Recommended)",
            Self::Integrated => "AI Painted Box-Art Logo",
        }
    }
}

// ============================================================================
// Cross-Platform Host Tool & Path Discovery (Windows + macOS/Linux)
// ============================================================================

pub struct HostTools;

impl HostTools {
    pub fn home_dir() -> PathBuf {
        dirs::home_dir().unwrap_or_else(|| PathBuf::from("."))
    }

    pub fn exe_dir() -> PathBuf {
        env::current_exe()
            .ok()
            .and_then(|p| p.parent().map(|d| d.to_path_buf()))
            .unwrap_or_else(|| env::current_dir().unwrap_or_else(|_| PathBuf::from(".")))
    }

    pub fn bundled_resources_dir() -> Option<PathBuf> {
        let exe_dir = Self::exe_dir();
        let candidates = [
            exe_dir.join("resources"),
            exe_dir.join("Resources"),
            exe_dir.join("../Resources"),
            Self::home_dir().join("Applications/eXoDOS Toolkit.app/Contents/Resources"),
        ];
        for c in candidates {
            if c.is_dir() {
                return Some(c);
            }
        }
        None
    }

    pub fn app_data_dir() -> PathBuf {
        #[cfg(target_os = "windows")]
        {
            dirs::data_local_dir()
                .unwrap_or_else(|| Self::home_dir().join("AppData\\Local"))
                .join("eXoDOS Toolkit")
        }
        #[cfg(target_os = "macos")]
        {
            Self::home_dir().join("Library/Application Support/eXoDOS Toolkit")
        }
        #[cfg(not(any(target_os = "windows", target_os = "macos")))]
        {
            dirs::data_local_dir()
                .unwrap_or_else(|| Self::home_dir().join(".local/share"))
                .join("exodos-toolkit")
        }
    }

    pub fn logs_dir() -> PathBuf {
        #[cfg(target_os = "macos")]
        {
            Self::home_dir().join("Library/Logs/eXoDOS Toolkit")
        }
        #[cfg(not(target_os = "macos"))]
        {
            Self::app_data_dir().join("logs")
        }
    }

    pub fn runtime_root() -> PathBuf {
        let primary = Self::home_dir().join(".exodos-toolkit");
        let legacy = Self::home_dir().join(".mister-dos-pack");
        if primary.exists() {
            primary
        } else if legacy.exists() {
            legacy
        } else {
            primary
        }
    }

    pub fn managed_dosassets_root() -> PathBuf {
        Self::runtime_root().join("dosassets")
    }

    pub fn ai_ansi_cache_dir() -> PathBuf {
        if let Ok(env_dir) = env::var("EXODOS_AI_ANSI_CACHE").or_else(|_| env::var("MISTER_AI_ANSI_CACHE")) {
            let trimmed = env_dir.trim();
            if !trimmed.is_empty() {
                return PathBuf::from(trimmed);
            }
        }
        Self::app_data_dir().join("ai_ansi_cache")
    }

    pub fn default_output_dir() -> String {
        let home = Self::home_dir();
        let legacy = home.join("MisterPacks");
        if legacy.exists() {
            return legacy.to_string_lossy().to_string();
        }
        home.join("eXoDOS_Packs").to_string_lossy().to_string()
    }

    pub fn default_converter() -> Option<String> {
        if let Some(res) = Self::bundled_resources_dir() {
            let c = res.join("ExoDOSConverter");
            if c.join("packcli/__main__.py").is_file() {
                return Some(c.to_string_lossy().to_string());
            }
        }
        let proj = Self::home_dir().join("Projects/ExoDOSConverter");
        if proj.join("packcli/__main__.py").is_file() {
            return Some(proj.to_string_lossy().to_string());
        }
        None
    }

    pub fn dosforge_source() -> String {
        if let Some(res) = Self::bundled_resources_dir() {
            let c = res.join("dosforge/src");
            if c.join("dosforge/__init__.py").is_file() {
                return c.to_string_lossy().to_string();
            }
        }
        Self::home_dir()
            .join("Projects/dosforge/src")
            .to_string_lossy()
            .to_string()
    }

    pub fn bundled_dosassets_root() -> Option<String> {
        let res = Self::bundled_resources_dir()?;
        let p = res.join("dosassets");
        if p.is_dir() {
            Some(p.to_string_lossy().to_string())
        } else {
            None
        }
    }

    pub fn search_directories() -> Vec<PathBuf> {
        let mut dirs_list = Vec::new();
        if let Some(res) = Self::bundled_resources_dir() {
            let bin = res.join("runtime/bin");
            if bin.is_dir() {
                dirs_list.push(bin);
            }
            let py = res.join("runtime/py");
            if py.is_dir() {
                dirs_list.push(py);
            }
        }
        let home = Self::home_dir();
        dirs_list.push(home.join(".exodos-toolkit/prefix/bin"));
        dirs_list.push(home.join(".exodos-toolkit/bin"));
        dirs_list.push(home.join(".mister-dos-pack/prefix/bin"));
        dirs_list.push(home.join(".mister-dos-pack/bin"));

        #[cfg(target_os = "windows")]
        {
            dirs_list.push(Self::app_data_dir().join("runtime\\bin"));
            dirs_list.push(Self::app_data_dir().join("runtime\\py"));
            dirs_list.push(PathBuf::from("C:\\Program Files\\qemu"));
            dirs_list.push(
                dirs::data_local_dir()
                    .unwrap_or_else(|| home.join("AppData\\Local"))
                    .join("agy\\bin"),
            );
            dirs_list.push(home.join(".local\\bin"));
        }
        #[cfg(not(target_os = "windows"))]
        {
            dirs_list.push(PathBuf::from("/opt/homebrew/bin"));
            dirs_list.push(PathBuf::from("/usr/local/bin"));
            dirs_list.push(home.join(".local/bin"));
            dirs_list.push(PathBuf::from("/usr/bin"));
            dirs_list.push(PathBuf::from("/bin"));
        }
        dirs_list
    }

    pub fn path_environment() -> String {
        let sep = if cfg!(target_os = "windows") { ";" } else { ":" };
        let mut parts: Vec<String> = Self::search_directories()
            .into_iter()
            .map(|p| p.to_string_lossy().to_string())
            .collect();
        if let Ok(existing) = env::var("PATH") {
            if !existing.is_empty() {
                parts.push(existing);
            }
        }
        parts.join(sep)
    }

    pub fn locate(name: &str) -> Option<String> {
        let exts: &[&str] = if cfg!(target_os = "windows") {
            &[".exe", ".cmd", ".bat", ""]
        } else {
            &[""]
        };
        for dir in Self::search_directories() {
            for ext in exts {
                let p = dir.join(format!("{name}{ext}"));
                if p.is_file() {
                    return Some(p.to_string_lossy().to_string());
                }
            }
        }
        if let Ok(path_var) = env::var("PATH") {
            for dir in env::split_paths(&path_var) {
                for ext in exts {
                    let p = dir.join(format!("{name}{ext}"));
                    if p.is_file() {
                        return Some(p.to_string_lossy().to_string());
                    }
                }
            }
        }
        None
    }

    pub fn find_python() -> Option<String> {
        if let Some(res) = Self::bundled_resources_dir() {
            for rel in ["runtime/py/python.exe", "runtime/py/bin/python3"] {
                let p = res.join(rel);
                if p.is_file() {
                    return Some(p.to_string_lossy().to_string());
                }
            }
        }
        for root in [Self::home_dir().join(".exodos-toolkit"), Self::home_dir().join(".mister-dos-pack")] {
            for rel in ["py/python.exe", "py/Scripts/python.exe", "py/bin/python3"] {
                let p = root.join(rel);
                if p.is_file() {
                    return Some(p.to_string_lossy().to_string());
                }
            }
        }
        Self::locate("python3").or_else(|| Self::locate("python"))
    }

    pub fn required_tools(dos_base: DosBase) -> &'static [&'static str] {
        #[cfg(target_os = "windows")]
        {
            match dos_base {
                DosBase::MsDos71 => &["qemu-img", "qemu-system-i386", "mformat", "mcopy", "mmd", "mattrib"],
                DosBase::FreeDos | DosBase::MsDos622 => &["qemu-img", "mformat", "mcopy", "mmd", "mattrib"],
            }
        }
        #[cfg(not(target_os = "windows"))]
        {
            match dos_base {
                DosBase::MsDos71 => &[
                    "qemu-img",
                    "qemu-system-i386",
                    "mformat",
                    "mcopy",
                    "mmd",
                    "mattrib",
                    "cabextract",
                ],
                DosBase::FreeDos | DosBase::MsDos622 => &["qemu-img", "mformat", "mcopy", "mmd", "mattrib"],
            }
        }
    }

    pub fn normalize_collection_root(raw: &str) -> String {
        let trimmed = raw.trim();
        if trimmed.is_empty() {
            return String::new();
        }
        let p = PathBuf::from(trimmed);
        if p.join("eXo").join("eXoDOS").is_dir() {
            return p.to_string_lossy().to_string();
        }
        if p.file_name().and_then(|s| s.to_str()).map(|s| s.eq_ignore_ascii_case("eXoDOS")).unwrap_or(false) {
            if let Some(parent) = p.parent() {
                if parent.file_name().and_then(|s| s.to_str()).map(|s| s.eq_ignore_ascii_case("eXo")).unwrap_or(false) {
                    if let Some(grand) = parent.parent() {
                        return grand.to_string_lossy().to_string();
                    }
                }
            }
        }
        if p.file_name().and_then(|s| s.to_str()).map(|s| s.eq_ignore_ascii_case("eXo")).unwrap_or(false) {
            if let Some(parent) = p.parent() {
                if parent.join("eXo").join("eXoDOS").is_dir() {
                    return parent.to_string_lossy().to_string();
                }
            }
        }
        trimmed.to_string()
    }

    pub fn auto_detect_collection() -> Option<String> {
        #[cfg(target_os = "windows")]
        {
            for letter in b'C'..=b'Z' {
                let drive = format!("{}:\\", letter as char);
                for sub in ["eXoDOS", "eXoDOS v6", "Games\\eXoDOS", ""] {
                    let cand = if sub.is_empty() {
                        PathBuf::from(&drive)
                    } else {
                        PathBuf::from(&drive).join(sub)
                    };
                    if cand.join("eXo").join("eXoDOS").is_dir() {
                        return Some(cand.to_string_lossy().to_string());
                    }
                }
            }
        }
        #[cfg(target_os = "macos")]
        {
            if let Ok(entries) = fs::read_dir("/Volumes") {
                for entry in entries.flatten() {
                    let vol = entry.path();
                    for sub in ["eXoDOS", "eXoDOS v6", ""] {
                        let cand = if sub.is_empty() { vol.clone() } else { vol.join(sub) };
                        if cand.join("eXo/eXoDOS").is_dir() {
                            return Some(cand.to_string_lossy().to_string());
                        }
                    }
                }
            }
        }
        None
    }

    pub fn normalize_win3x_collection_root(raw: &str) -> String {
        let trimmed = raw.trim();
        if trimmed.is_empty() {
            return String::new();
        }
        let p = PathBuf::from(trimmed);
        let has_w3x = |dir: &Path| {
            dir.join("eXo").join("eXoWin3x").is_dir() || dir.join("eXo").join("eXoWin3X").is_dir()
        };
        if has_w3x(&p) {
            return p.to_string_lossy().to_string();
        }
        if let Some(parent) = p.parent() {
            if has_w3x(parent) {
                return parent.to_string_lossy().to_string();
            }
            if let Some(grand) = parent.parent() {
                if has_w3x(grand) {
                    return grand.to_string_lossy().to_string();
                }
            }
        }
        trimmed.to_string()
    }

    pub fn win3x_collection_zips_dir(raw: &str) -> Option<String> {
        let norm = Self::normalize_win3x_collection_root(raw);
        if norm.is_empty() {
            return None;
        }
        let p = PathBuf::from(&norm);
        for sub in ["eXoWin3x", "eXoWin3X"] {
            let full = p.join("eXo").join(sub);
            if full.is_dir() {
                return Some(full.to_string_lossy().to_string());
            }
        }
        None
    }

    pub fn auto_detect_win3x_collection() -> Option<String> {
        #[cfg(target_os = "windows")]
        {
            for letter in b'C'..=b'Z' {
                let drive = format!("{}:\\", letter as char);
                for sub in ["eXoWin3x", "eXoWin3X", "Games\\eXoWin3x", ""] {
                    let cand = if sub.is_empty() {
                        PathBuf::from(&drive)
                    } else {
                        PathBuf::from(&drive).join(sub)
                    };
                    if Self::win3x_collection_zips_dir(&cand.to_string_lossy()).is_some() {
                        return Some(cand.to_string_lossy().to_string());
                    }
                }
            }
        }
        #[cfg(target_os = "macos")]
        {
            if let Ok(entries) = fs::read_dir("/Volumes") {
                for entry in entries.flatten() {
                    let vol = entry.path();
                    for sub in ["eXoWin3x", "eXoWin3X", ""] {
                        let cand = if sub.is_empty() { vol.clone() } else { vol.join(sub) };
                        if Self::win3x_collection_zips_dir(&cand.to_string_lossy()).is_some() {
                            return Some(cand.to_string_lossy().to_string());
                        }
                    }
                }
            }
        }
        let home_cand = Self::home_dir().join("eXoWin3x");
        if Self::win3x_collection_zips_dir(&home_cand.to_string_lossy()).is_some() {
            return Some(home_cand.to_string_lossy().to_string());
        }
        None
    }

    pub fn win3x_cache_dir() -> PathBuf {
        #[cfg(target_os = "macos")]
        {
            Self::home_dir().join("Library/Caches/eXoDOS Toolkit/win3x")
        }
        #[cfg(target_os = "windows")]
        {
            Self::app_data_dir().join("win3x")
        }
        #[cfg(not(any(target_os = "windows", target_os = "macos")))]
        {
            Self::home_dir().join(".cache/exodos-toolkit/win3x")
        }
    }

    pub fn win3x_boot_base_status(dosassets: &str, converter: &str) -> (bool, String, Option<String>) {
        let mut base_dirs: Vec<PathBuf> = vec![Self::win3x_cache_dir().join("dos71_base")];
        if !dosassets.trim().is_empty() {
            let da = PathBuf::from(dosassets.trim());
            base_dirs.push(da.join("dos71_base"));
            base_dirs.push(da.join("win3x_base"));
            base_dirs.push(da);
        }
        base_dirs.push(Self::managed_dosassets_root().join("dos71_base"));

        for cand in base_dirs {
            if cand.join("mbr.bin").is_file()
                && cand.join("vbr0.bin").is_file()
                && cand.join("vbr2.bin").is_file()
                && cand.join("root").join("IO.SYS").is_file()
            {
                return (
                    true,
                    "W3XSTART MS-DOS 7.1 base cached & ready".to_string(),
                    Some(Self::display_path(&cand.to_string_lossy())),
                );
            }
        }

        let mut zip_cands: Vec<PathBuf> = Vec::new();
        if !dosassets.trim().is_empty() {
            let da = PathBuf::from(dosassets.trim());
            if da.is_file()
                && da
                    .extension()
                    .and_then(|s| s.to_str())
                    .map(|s| s.eq_ignore_ascii_case("zip"))
                    .unwrap_or(false)
            {
                zip_cands.push(da);
            } else {
                zip_cands.push(da.join("exowin3x_base.zip"));
            }
        }
        if !converter.trim().is_empty() {
            zip_cands.push(PathBuf::from(converter.trim()).join("data/mister/exowin3x_base.zip"));
        }
        zip_cands.push(Self::managed_dosassets_root().join("exowin3x_base.zip"));

        for zc in zip_cands {
            if zc.is_file() {
                return (
                    true,
                    "exowin3x_base.zip ready (extracts automatically)".to_string(),
                    Some(Self::display_path(&zc.to_string_lossy())),
                );
            }
        }

        if let Some(img) = Self::msdos71_boot_image(dosassets) {
            return (
                true,
                "Win95 OSR2 Boot.img ready (auto-patches W3XSTART)".to_string(),
                Some(Self::display_path(&img)),
            );
        }

        (
            false,
            "Choose your Windows 95 OSR2 Boot.img (or exowin3x_base.zip) to build FAT32 Windows 3.1 VHDs.".to_string(),
            None,
        )
    }

    #[allow(unused_mut)]
    pub fn detect_device_destinations() -> Vec<String> {
        let mut found = Vec::new();
        #[cfg(target_os = "windows")]
        {
            for letter in b'D'..=b'Z' {
                let drive = PathBuf::from(format!("{}:\\", letter as char));
                if !drive.is_dir() {
                    continue;
                }
                for sub in ["games\\Z486", "games\\z486", "games\\AO486", "games\\ao486", "games\\PCXT"] {
                    let cand = drive.join(sub);
                    if cand.is_dir() {
                        found.push(cand.to_string_lossy().to_string());
                    }
                }
            }
        }
        #[cfg(target_os = "macos")]
        {
            if let Ok(entries) = fs::read_dir("/Volumes") {
                for entry in entries.flatten() {
                    let vol = entry.path();
                    for sub in ["games/Z486", "games/z486", "games/AO486", "games/ao486"] {
                        let cand = vol.join(sub);
                        if cand.is_dir() {
                            found.push(cand.to_string_lossy().to_string());
                        }
                    }
                }
            }
        }
        found
    }

    pub fn is_mister_sd_root(path: &str) -> bool {
        let p = Path::new(path.trim());
        if !p.is_dir() {
            return false;
        }
        let Ok(entries) = fs::read_dir(p) else {
            return false;
        };
        let mut has_games = false;
        for entry in entries.flatten() {
            if let Some(name) = entry.file_name().to_str() {
                let low = name.to_lowercase();
                if matches!(
                    low.as_str(),
                    "mister.ini" | "downloader.ini" | "mister" | "mister_exo" | "_computer" | "_console"
                ) {
                    return true;
                }
                if low == "games" && entry.path().is_dir() {
                    has_games = true;
                }
            }
        }
        if has_games {
            let g = p.join("games");
            for sub in ["Z486", "z486", "AO486", "ao486", "eXoDOS", "eXoWin3x"] {
                if g.join(sub).is_dir() {
                    return true;
                }
            }
        }
        false
    }

    #[allow(unused_mut)]
    pub fn detect_mister_sd_roots() -> Vec<String> {
        let mut found = Vec::new();
        #[cfg(target_os = "windows")]
        {
            for letter in b'D'..=b'Z' {
                let drive = format!("{}:\\", letter as char);
                if Self::is_mister_sd_root(&drive) {
                    found.push(drive);
                }
            }
        }
        #[cfg(target_os = "macos")]
        {
            if let Ok(entries) = fs::read_dir("/Volumes") {
                for entry in entries.flatten() {
                    let s = entry.path().to_string_lossy().to_string();
                    if Self::is_mister_sd_root(&s) {
                        found.push(s);
                    }
                }
            }
        }
        found
    }

    pub fn msdos71_boot_image(dosassets: &str) -> Option<String> {
        let trimmed = dosassets.trim();
        let mut roots: Vec<PathBuf> = Vec::new();
        if !trimmed.is_empty() {
            roots.push(PathBuf::from(trimmed));
        }
        roots.push(Self::managed_dosassets_root());
        roots.push(Self::home_dir().join("Projects/dosforge/dosassets"));

        for root in roots {
            if root.is_file() {
                let ext = root.extension().and_then(|s| s.to_str()).unwrap_or("").to_lowercase();
                if ext == "img" || ext == "ima" {
                    return Some(root.to_string_lossy().to_string());
                }
                continue;
            }
            for sub in ["w95", "msdos71", ""] {
                let dir = if sub.is_empty() { root.clone() } else { root.join(sub) };
                if let Ok(entries) = fs::read_dir(&dir) {
                    let mut imgs: Vec<PathBuf> = entries
                        .flatten()
                        .map(|e| e.path())
                        .filter(|p| {
                            p.is_file()
                                && matches!(
                                    p.extension().and_then(|s| s.to_str()).map(|s| s.to_lowercase()).as_deref(),
                                    Some("img" | "ima")
                                )
                        })
                        .collect();
                    imgs.sort();
                    if let Some(boot) = imgs.iter().find(|p| {
                        p.file_name()
                            .and_then(|s| s.to_str())
                            .map(|s| s.to_lowercase().contains("boot"))
                            .unwrap_or(false)
                    }) {
                        return Some(boot.to_string_lossy().to_string());
                    }
                    if let Some(first) = imgs.first() {
                        return Some(first.to_string_lossy().to_string());
                    }
                }
            }
        }
        None
    }

    pub fn freedos_assets_root(dosassets: &str) -> Option<String> {
        let mut candidates: Vec<PathBuf> = Vec::new();
        if !dosassets.trim().is_empty() {
            candidates.push(PathBuf::from(dosassets.trim()));
        }
        if let Some(b) = Self::bundled_dosassets_root() {
            candidates.push(PathBuf::from(b));
        }
        candidates.push(Self::managed_dosassets_root());
        candidates.push(Self::home_dir().join("Projects/dosforge/dosassets"));

        for root in candidates {
            if root.join("freedos/KERNEL.SYS").is_file() {
                return Some(root.to_string_lossy().to_string());
            }
            if root.join("KERNEL.SYS").is_file() {
                if let Some(p) = root.parent() {
                    return Some(p.to_string_lossy().to_string());
                }
            }
        }
        None
    }

    pub fn msdos622_boot_image(dosassets: &str) -> Option<(String, usize)> {
        let mut candidates: Vec<PathBuf> = Vec::new();
        if !dosassets.trim().is_empty() {
            candidates.push(PathBuf::from(dosassets.trim()));
        }
        candidates.push(Self::managed_dosassets_root());
        candidates.push(Self::home_dir().join("Projects/dosforge/dosassets"));

        for root in candidates {
            for sub in ["msdos622", ""] {
                let dir = if sub.is_empty() { root.clone() } else { root.join(sub) };
                if let Ok(entries) = fs::read_dir(&dir) {
                    let count = entries
                        .flatten()
                        .filter(|e| {
                            e.path().is_file()
                                && matches!(
                                    e.path().extension().and_then(|s| s.to_str()).map(|s| s.to_lowercase()).as_deref(),
                                    Some("img" | "ima")
                                )
                        })
                        .count();
                    if count > 0 {
                        let effective = if sub.is_empty() {
                            root.parent().unwrap_or(&root).to_string_lossy().to_string()
                        } else {
                            root.to_string_lossy().to_string()
                        };
                        return Some((effective, count));
                    }
                }
            }
        }
        None
    }

    pub fn stage_boot_disk_image(file: &Path) -> std::io::Result<String> {
        let dest_dir = Self::managed_dosassets_root().join("w95");
        fs::create_dir_all(&dest_dir)?;
        let dest = dest_dir.join("Boot.img");
        fs::copy(file, &dest)?;
        Ok(Self::managed_dosassets_root().to_string_lossy().to_string())
    }

    pub fn stage_msdos622_disks(files: &[PathBuf]) -> std::io::Result<String> {
        let dest_dir = Self::managed_dosassets_root().join("msdos622");
        fs::create_dir_all(&dest_dir)?;
        for src in files {
            if let Some(name) = src.file_name() {
                fs::copy(src, dest_dir.join(name))?;
            }
        }
        Ok(Self::managed_dosassets_root().to_string_lossy().to_string())
    }

    pub fn display_path(path: &str) -> String {
        let trimmed = path.trim();
        if trimmed.is_empty() {
            return String::new();
        }
        let home = Self::home_dir().to_string_lossy().to_string();
        if !home.is_empty() && trimmed.starts_with(&home) {
            return format!("~{}", &trimmed[home.len()..]);
        }
        trimmed.to_string()
    }

    pub fn reveal_in_file_manager(path: &str) {
        let trimmed = path.trim();
        if trimmed.is_empty() {
            return;
        }
        let p = Path::new(trimmed);
        #[cfg(target_os = "windows")]
        {
            if p.is_file() {
                let _ = std::process::Command::new("explorer")
                    .arg(format!("/select,{}", trimmed))
                    .spawn();
                return;
            }
        }
        #[cfg(target_os = "macos")]
        {
            if p.is_file() {
                let _ = std::process::Command::new("open").args(["-R", trimmed]).spawn();
                return;
            }
        }
        let target = if p.exists() {
            p
        } else {
            p.parent().unwrap_or(p)
        };
        let _ = open::that(target);
    }
}
