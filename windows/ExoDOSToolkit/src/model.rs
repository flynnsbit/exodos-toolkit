//! Core application state, persistent settings, catalog filtering, live ANSI/Box Art preview,
//! AI ANSI batch generation, and `packcli build` background process orchestration.

use crate::ansi_renderer::render_ansi;
use crate::catalog::{
    load_catalog_with_meta, split_title_and_year, AiAnsiLayout, AiAnsiProvider, AiAnsiTitleStyle,
    AudioMode, CdFilterMode, CollectionMode, CuratedListFilter, DirectZipEstimate, DosBase, Game,
    HostTools, OutputFormat, ReadmePreviewStyle, SingleGameLaunchMode, StarterPackPreset,
    TargetCore, Win3xStarterPackPreset,
};
use base64::{engine::general_purpose::STANDARD as B64, Engine as _};
use eframe::egui::{self, ColorImage, TextureHandle, TextureOptions};
use serde::{Deserialize, Serialize};
use std::collections::{HashMap, HashSet};
use std::fs;
use std::io::{BufRead, BufReader, Write};
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::sync::{
    atomic::{AtomicBool, Ordering},
    mpsc::{self, Receiver, Sender},
    Arc, Mutex,
};
use std::thread;

#[cfg(target_os = "windows")]
use std::os::windows::process::CommandExt;

#[cfg(target_os = "windows")]
const CREATE_NO_WINDOW: u32 = 0x0800_0000;

fn configure_no_window(cmd: &mut Command) {
    #[cfg(target_os = "windows")]
    {
        cmd.creation_flags(CREATE_NO_WINDOW);
    }
    #[cfg(not(target_os = "windows"))]
    {
        let _ = cmd;
    }
}

#[derive(Clone, Debug)]
pub struct PreflightItem {
    pub id: &'static str,
    pub title: &'static str,
    pub ok: bool,
    pub detail: String,
    pub technical_detail: Option<String>,
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum BuildOutcome {
    Idle,
    Running(String),
    Succeeded {
        pack_dir: String,
        vhd_path: Option<String>,
    },
    Failed(String),
    Cancelled,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum PreviewTab {
    Readme,
    Readme2,
    BoxArt,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
#[serde(default)]
pub struct SavedSettings {
    pub collection_mode: CollectionMode,
    pub output_format: OutputFormat,
    pub direct_zip_cache_gb: u32,
    pub direct_zip_configure_ini: bool,
    pub direct_zip_skip_existing: bool,
    pub direct_zip_prune: bool,
    pub converter: String,
    pub collection: String,
    pub win3x_collection: String,
    pub win3x_stream_vhd_mb: u32,
    pub win3x_resume_build: bool,
    pub dosassets: String,
    pub output: String,
    pub target_core: TargetCore,
    pub dos_base: DosBase,
    pub audio_mode: AudioMode,
    pub single_game_launch_mode: SingleGameLaunchMode,
    pub save_buffer_percent: i32,
    pub include_qemm: bool,
    pub generate_readme_ans: bool,
    pub readme_preview_style: ReadmePreviewStyle,
    pub mymenu_fullscreen_ansi: bool,
    pub mymenu_overlay_delay_secs: f64,
    pub ai_ansi_provider: AiAnsiProvider,
    pub ai_ansi_api_key: String,
    pub ai_ansi_model: String,
    pub ai_ansi_endpoint: String,
    pub ai_ansi_layout: AiAnsiLayout,
    pub ai_ansi_title_style: AiAnsiTitleStyle,
    pub auto_generate_ai_ansi_on_build: bool,
    pub regenerate_existing_ai_ansi_on_build: bool,
    pub has_completed_wizard: bool,
}

impl Default for SavedSettings {
    fn default() -> Self {
        let converter = HostTools::default_converter().unwrap_or_default();
        let collection = HostTools::auto_detect_collection().unwrap_or_default();
        let win3x_collection = HostTools::auto_detect_win3x_collection().unwrap_or_default();
        let dosassets = if HostTools::msdos71_boot_image(&HostTools::managed_dosassets_root().to_string_lossy()).is_some() {
            HostTools::managed_dosassets_root().to_string_lossy().to_string()
        } else {
            let dev = HostTools::home_dir().join("Projects/dosforge/dosassets");
            if HostTools::msdos71_boot_image(&dev.to_string_lossy()).is_some() {
                dev.to_string_lossy().to_string()
            } else {
                String::new()
            }
        };
        let agy_installed = HostTools::locate("agy").is_some();
        let ai_provider = if agy_installed {
            AiAnsiProvider::AntigravityCli
        } else {
            AiAnsiProvider::Off
        };
        Self {
            collection_mode: CollectionMode::ExoDos,
            output_format: OutputFormat::Vhd,
            direct_zip_cache_gb: 32,
            direct_zip_configure_ini: true,
            direct_zip_skip_existing: true,
            direct_zip_prune: false,
            converter,
            collection,
            win3x_collection,
            win3x_stream_vhd_mb: 0,
            win3x_resume_build: false,
            dosassets,
            output: HostTools::default_output_dir(),
            target_core: TargetCore::MisterAO486,
            dos_base: DosBase::MsDos71,
            audio_mode: AudioMode::SoundBlaster,
            single_game_launch_mode: SingleGameLaunchMode::Direct,
            save_buffer_percent: 10,
            include_qemm: true,
            generate_readme_ans: true,
            readme_preview_style: ReadmePreviewStyle::Art,
            mymenu_fullscreen_ansi: false,
            mymenu_overlay_delay_secs: 2.0,
            ai_ansi_provider: ai_provider,
            ai_ansi_api_key: String::new(),
            ai_ansi_model: ai_provider.default_model().to_string(),
            ai_ansi_endpoint: "http://127.0.0.1:1337/v1".to_string(),
            ai_ansi_layout: AiAnsiLayout::Full80,
            ai_ansi_title_style: AiAnsiTitleStyle::TheDraw,
            auto_generate_ai_ansi_on_build: false,
            regenerate_existing_ai_ansi_on_build: false,
            has_completed_wizard: false,
        }
    }
}

pub struct CachedPreview {
    pub title: String,
    pub is_ai_enhanced: bool,
    pub art_image: ColorImage,
    pub meta_image: ColorImage,
    pub box_art_path: Option<String>,
}

pub enum BgEvent {
    PreviewReady {
        req_id: u64,
        cache_key: String,
        slug: String,
        clear_ai: bool,
        title: String,
        is_ai: bool,
        art: ColorImage,
        meta: ColorImage,
        box_art_path: Option<String>,
    },
    PreviewError {
        req_id: u64,
        message: String,
    },
    BoxArtReady {
        path: String,
        image: ColorImage,
    },
    LogLine(String),
    BuildPhase(String),
    BuildFinished {
        exit_code: i32,
        pack_dir: Option<String>,
        vhd_path: Option<String>,
        last_error: Option<String>,
        cancelled: bool,
    },
    AiBatchGameDone {
        title: String,
        slug: String,
        art: Option<ColorImage>,
        meta: Option<ColorImage>,
        box_art_path: Option<String>,
    },
    CopyStatus {
        done: bool,
        message: String,
    },
    DirectZipEstimateReady {
        req_id: u64,
        estimate: Option<DirectZipEstimate>,
    },
}

pub struct PackModel {
    pub settings: SavedSettings,
    pub pack_name: String,

    // Catalog & filter state
    pub games: Vec<Game>,
    pub filtered_indices: Vec<usize>,
    pub catalog_note: String,
    pub query: String,
    pub show_selected_only: bool,
    pub curated_filter: CuratedListFilter,
    pub cd_filter: CdFilterMode,
    pub selected_genres: HashSet<String>,
    pub selected_years: HashSet<String>,
    pub available_genres: Vec<(String, usize)>,
    pub available_years: Vec<(String, usize)>,
    pub curated_counts: HashMap<CuratedListFilter, usize>,
    pub total_cd_games: usize,
    pub selection: HashSet<String>,
    pub saved_selection_by_mode: HashMap<CollectionMode, HashSet<String>>,
    pub filter_dirty: bool,

    // UI popovers & modals
    pub show_genres_popover: bool,
    pub genre_search: String,
    pub show_years_popover: bool,
    pub show_wizard: bool,
    pub wizard_step: usize,
    pub show_settings: bool,
    pub show_preview_modal: bool,
    pub preview_tab: PreviewTab,
    pub show_setup_details: bool,
    pub log_expanded: bool,
    pub transient_error: Option<String>,

    // Preview state
    pub previewed_game_title: Option<String>,
    pub previewed_game: Option<Game>,
    pub preview_is_ai: bool,
    pub preview_loading: bool,
    pub preview_ai_enhancing: bool,
    pub preview_error: Option<String>,
    pub preview_art_tex: Option<TextureHandle>,
    pub preview_meta_tex: Option<TextureHandle>,
    pub preview_box_tex: Option<TextureHandle>,
    pub preview_box_path: Option<String>,
    pub preview_box_loading_path: Option<String>,
    pub preview_cache: HashMap<String, CachedPreview>,
    pub ai_cached_slugs: HashSet<String>,
    preview_req_id: u64,

    // Environment & build state
    pub preflight: Vec<PreflightItem>,
    pub detected_destinations: Vec<String>,
    pub detected_mister_sd_roots: Vec<String>,
    pub direct_zip_estimate: Option<DirectZipEstimate>,
    pub direct_zip_estimating: bool,
    direct_zip_est_req_id: u64,
    pub running: bool,
    pub build_outcome: BuildOutcome,
    pub log: String,
    pub is_copying: bool,
    pub copy_status: Option<String>,

    // Background worker channels
    tx: Sender<BgEvent>,
    rx: Receiver<BgEvent>,
    cancel_flag: Arc<AtomicBool>,
    active_child_pid: Arc<Mutex<Option<u32>>>,
}

impl PackModel {
    pub fn new() -> Self {
        let mut settings = Self::load_settings();
        if settings.converter.is_empty()
            || !Path::new(&settings.converter).join("packcli/__main__.py").is_file()
        {
            if let Some(c) = HostTools::default_converter() {
                settings.converter = c;
            }
        }
        if settings.collection.is_empty() {
            if let Some(col) = HostTools::auto_detect_collection() {
                settings.collection = col;
            }
        }
        if settings.win3x_collection.is_empty() {
            if let Some(col) = HostTools::auto_detect_win3x_collection() {
                settings.win3x_collection = col;
            }
        }
        if settings.output.is_empty() {
            settings.output = HostTools::default_output_dir();
        }

        let (tx, rx) = mpsc::channel();
        let mut model = Self {
            settings,
            pack_name: String::new(),
            games: Vec::new(),
            filtered_indices: Vec::new(),
            catalog_note: String::new(),
            query: String::new(),
            show_selected_only: false,
            curated_filter: CuratedListFilter::All,
            cd_filter: CdFilterMode::All,
            selected_genres: HashSet::new(),
            selected_years: HashSet::new(),
            available_genres: Vec::new(),
            available_years: Vec::new(),
            curated_counts: HashMap::new(),
            total_cd_games: 0,
            selection: HashSet::new(),
            saved_selection_by_mode: HashMap::new(),
            filter_dirty: true,
            show_genres_popover: false,
            genre_search: String::new(),
            show_years_popover: false,
            show_wizard: false,
            wizard_step: 0,
            show_settings: false,
            show_preview_modal: false,
            preview_tab: PreviewTab::Readme,
            show_setup_details: false,
            log_expanded: false,
            transient_error: None,
            previewed_game_title: None,
            previewed_game: None,
            preview_is_ai: false,
            preview_loading: false,
            preview_ai_enhancing: false,
            preview_error: None,
            preview_art_tex: None,
            preview_meta_tex: None,
            preview_box_tex: None,
            preview_box_path: None,
            preview_box_loading_path: None,
            preview_cache: HashMap::new(),
            ai_cached_slugs: HashSet::new(),
            preview_req_id: 0,
            preflight: Vec::new(),
            detected_destinations: Vec::new(),
            detected_mister_sd_roots: Vec::new(),
            direct_zip_estimate: None,
            direct_zip_estimating: false,
            direct_zip_est_req_id: 0,
            running: false,
            build_outcome: BuildOutcome::Idle,
            log: String::new(),
            is_copying: false,
            copy_status: None,
            tx,
            rx,
            cancel_flag: Arc::new(AtomicBool::new(false)),
            active_child_pid: Arc::new(Mutex::new(None)),
        };

        model.refresh_ai_cache_index();
        model.reload_catalog();
        model.refresh_environment();
        if !model.settings.has_completed_wizard && !model.all_preflight_ok() {
            model.show_wizard = true;
            model.wizard_step = if model.needs_tool_setup() { 0 } else { 1 };
        }
        model
    }

    fn settings_path() -> PathBuf {
        HostTools::app_data_dir().join("settings.json")
    }

    fn load_settings() -> SavedSettings {
        let p = Self::settings_path();
        if let Ok(text) = fs::read_to_string(&p) {
            if let Ok(s) = serde_json::from_str::<SavedSettings>(&text) {
                return s;
            }
        }
        SavedSettings::default()
    }

    pub fn save_settings(&self) {
        let p = Self::settings_path();
        if let Some(parent) = p.parent() {
            let _ = fs::create_dir_all(parent);
        }
        if let Ok(json) = serde_json::to_string_pretty(&self.settings) {
            let _ = fs::write(&p, json);
        }
    }

    pub fn refresh_ai_cache_index(&mut self) {
        let mut slugs = HashSet::new();
        let dir = HostTools::ai_ansi_cache_dir();
        if let Ok(entries) = fs::read_dir(&dir) {
            for entry in entries.flatten() {
                if let Some(name) = entry.file_name().to_str() {
                    if let Some(stem) = name.strip_suffix(".ans") {
                        slugs.insert(stem.to_string());
                    }
                }
            }
        }
        self.ai_cached_slugs = slugs;
    }

    pub fn is_win3x_mode(&self) -> bool {
        self.settings.collection_mode == CollectionMode::ExoWin3x
    }

    pub fn is_direct_zip_mode(&self) -> bool {
        self.settings.output_format == OutputFormat::DirectZip
    }

    pub fn switch_output_format(&mut self, fmt: OutputFormat) {
        if self.settings.output_format == fmt || self.running {
            return;
        }
        self.settings.output_format = fmt;
        self.build_outcome = BuildOutcome::Idle;
        self.copy_status = None;
        self.save_settings();
        self.refresh_environment();
        self.request_direct_zip_estimate();
    }

    pub fn request_direct_zip_estimate(&mut self) {
        if !self.is_direct_zip_mode() || self.selection.is_empty() {
            self.direct_zip_estimate = None;
            self.direct_zip_estimating = false;
            return;
        }
        let col_root = self.active_collection_path();
        if col_root.is_empty() {
            self.direct_zip_estimate = None;
            self.direct_zip_estimating = false;
            return;
        }
        let Some(python) = HostTools::find_python() else {
            self.direct_zip_estimate = None;
            self.direct_zip_estimating = false;
            return;
        };
        if !Path::new(&self.settings.converter)
            .join("packcli/direct_zip.py")
            .is_file()
        {
            self.direct_zip_estimate = None;
            self.direct_zip_estimating = false;
            return;
        }

        self.direct_zip_est_req_id += 1;
        let req_id = self.direct_zip_est_req_id;
        self.direct_zip_estimating = true;

        let conv_dir = self.settings.converter.clone();
        let col_type = self.settings.collection_mode.raw().to_string();
        let out_dir = self.settings.output.clone();
        let pack_name = self.effective_pack_name();
        let cache_gb = self.settings.direct_zip_cache_gb.max(4);
        let titles_text: String = self
            .selected_games()
            .into_iter()
            .map(|g| g.title.as_str())
            .collect::<Vec<_>>()
            .join("\n")
            + "\n";
        let tx = self.tx.clone();

        thread::spawn(move || {
            let mut cmd = Command::new(&python);
            configure_no_window(&mut cmd);
            cmd.args([
                "-m",
                "packcli",
                "direct-zip-estimate",
                "--collection",
                &col_root,
                "--collection-type",
                &col_type,
                "--output",
                &out_dir,
                "--pack-name",
                &pack_name,
                "--cache-gb",
                &cache_gb.to_string(),
            ])
            .current_dir(&conv_dir)
            .env("PATH", HostTools::path_environment())
            .env("PYTHONPATH", &conv_dir)
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .stderr(Stdio::null());

            let parsed = if let Ok(mut child) = cmd.spawn() {
                if let Some(mut stdin) = child.stdin.take() {
                    let _ = stdin.write_all(titles_text.as_bytes());
                }
                if let Ok(out) = child.wait_with_output() {
                    if out.status.success() {
                        serde_json::from_slice::<serde_json::Value>(&out.stdout).ok().map(|v| {
                            DirectZipEstimate {
                                matched_count: v.get("matched_count").and_then(|x| x.as_u64()).unwrap_or(0) as usize,
                                missing_count: v.get("missing_count").and_then(|x| x.as_u64()).unwrap_or(0) as usize,
                                oversized_fat32_count: v.get("oversized_fat32_count").and_then(|x| x.as_u64()).unwrap_or(0) as usize,
                                total_zip_bytes: v.get("total_zip_bytes").and_then(|x| x.as_u64()).unwrap_or(0),
                                already_present_count: v.get("already_present_count").and_then(|x| x.as_u64()).unwrap_or(0) as usize,
                                bytes_to_copy: v.get("bytes_to_copy").and_then(|x| x.as_u64()).unwrap_or(0),
                                cache_gb: v.get("cache_gb").and_then(|x| x.as_u64()).unwrap_or(cache_gb as u64) as u32,
                                recommended_total_bytes: v.get("recommended_total_bytes").and_then(|x| x.as_u64()).unwrap_or(0),
                                dest_mode: v
                                    .get("dest_mode")
                                    .and_then(|x| x.as_str())
                                    .unwrap_or("staging_folder")
                                    .to_string(),
                                dest_games_dir: v
                                    .get("dest_games_dir")
                                    .and_then(|x| x.as_str())
                                    .unwrap_or("")
                                    .to_string(),
                                dest_free_bytes: v.get("dest_free_bytes").and_then(|x| x.as_u64()),
                                fits_copy: v.get("fits_copy").and_then(|x| x.as_bool()).unwrap_or(true),
                                fits_with_cache: v.get("fits_with_cache").and_then(|x| x.as_bool()).unwrap_or(true),
                            }
                        })
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            };

            let _ = tx.send(BgEvent::DirectZipEstimateReady {
                req_id,
                estimate: parsed,
            });
        });
    }

    pub fn active_collection_path(&self) -> String {
        if self.is_win3x_mode() {
            HostTools::normalize_win3x_collection_root(&self.settings.win3x_collection)
        } else {
            HostTools::normalize_collection_root(&self.settings.collection)
        }
    }

    pub fn switch_collection_mode(&mut self, new_mode: CollectionMode) {
        if self.settings.collection_mode == new_mode || self.running {
            return;
        }
        let prev_sel = std::mem::take(&mut self.selection);
        self.saved_selection_by_mode
            .insert(self.settings.collection_mode, prev_sel);
        self.settings.collection_mode = new_mode;
        self.query.clear();
        self.show_selected_only = false;
        self.curated_filter = CuratedListFilter::All;
        self.cd_filter = CdFilterMode::All;
        self.selected_genres.clear();
        self.selected_years.clear();
        self.pack_name.clear();
        self.previewed_game = None;
        self.previewed_game_title = None;
        self.preview_art_tex = None;
        self.preview_meta_tex = None;
        self.preview_box_tex = None;
        self.preview_box_path = None;
        self.preview_box_loading_path = None;
        self.preview_error = None;
        self.build_outcome = BuildOutcome::Idle;
        self.copy_status = None;
        self.selection = self
            .saved_selection_by_mode
            .remove(&new_mode)
            .unwrap_or_default();
        self.save_settings();
        self.reload_catalog();
        self.refresh_environment();
        self.request_direct_zip_estimate();
    }

    pub fn reload_catalog(&mut self) {
        let mode = self.settings.collection_mode;
        let csv_path = Path::new(&self.settings.converter)
            .join("data")
            .join(mode.csv_filename());
        self.games = load_catalog_with_meta(&csv_path, mode.metadata_tsv_filename());
        let valid_titles: HashSet<&str> = self.games.iter().map(|g| g.title.as_str()).collect();
        self.selection.retain(|t| valid_titles.contains(t.as_str()));
        self.catalog_note = if self.games.is_empty() {
            "Catalog not loaded".to_string()
        } else {
            format!("{} games in catalog", format_num(self.games.len()))
        };

        let mut genre_counts: HashMap<String, usize> = HashMap::new();
        let mut year_counts: HashMap<String, usize> = HashMap::new();
        let mut cd_count = 0usize;
        let mut curated: HashMap<CuratedListFilter, usize> = HashMap::new();

        for g in &self.games {
            if g.has_cd {
                cd_count += 1;
            }
            for genre in &g.genres {
                *genre_counts.entry(genre.clone()).or_insert(0) += 1;
            }
            if let Some(y) = &g.year {
                *year_counts.entry(y.clone()).or_insert(0) += 1;
            }
            for &cf in &CuratedListFilter::ALL {
                if cf.matches(g) {
                    *curated.entry(cf).or_insert(0) += 1;
                }
            }
        }

        let mut genres_vec: Vec<(String, usize)> = genre_counts.into_iter().collect();
        genres_vec.sort_by(|a, b| a.0.cmp(&b.0));
        let mut years_vec: Vec<(String, usize)> = year_counts.into_iter().collect();
        years_vec.sort_by(|a, b| a.0.cmp(&b.0));

        self.available_genres = genres_vec;
        self.available_years = years_vec;
        self.total_cd_games = cd_count;
        self.curated_counts = curated;
        self.filter_dirty = true;
        self.recompute_filtered();
    }

    pub fn has_active_filters(&self) -> bool {
        self.curated_filter != CuratedListFilter::All
            || self.cd_filter != CdFilterMode::All
            || !self.selected_genres.is_empty()
            || !self.selected_years.is_empty()
    }

    pub fn is_filtered_view(&self) -> bool {
        !self.query.trim().is_empty() || self.has_active_filters()
    }

    pub fn clear_filters(&mut self) {
        self.curated_filter = CuratedListFilter::All;
        self.cd_filter = CdFilterMode::All;
        self.selected_genres.clear();
        self.selected_years.clear();
        self.filter_dirty = true;
    }

    pub fn recompute_filtered(&mut self) {
        if !self.filter_dirty {
            return;
        }
        self.filter_dirty = false;
        let needle = self.query.trim().to_lowercase();
        let mut matched: Vec<usize> = Vec::with_capacity(self.games.len());
        for (idx, g) in self.games.iter().enumerate() {
            if self.show_selected_only && !self.selection.contains(&g.title) {
                continue;
            }
            if !self.curated_filter.matches(g) {
                continue;
            }
            match self.cd_filter {
                CdFilterMode::All => {}
                CdFilterMode::CdOnly => {
                    if !g.has_cd {
                        continue;
                    }
                }
                CdFilterMode::NoCd => {
                    if g.has_cd {
                        continue;
                    }
                }
            }
            if !self.selected_genres.is_empty()
                && !g.genres.iter().any(|gn| self.selected_genres.contains(gn))
            {
                continue;
            }
            if !self.selected_years.is_empty() {
                match &g.year {
                    Some(y) if self.selected_years.contains(y) => {}
                    _ => continue,
                }
            }
            if !needle.is_empty() {
                let hit = g.search_title_lower.contains(&needle)
                    || g.search_dosname_lower.contains(&needle)
                    || g.search_genres_lower.iter().any(|gn| gn.contains(&needle));
                if !hit {
                    continue;
                }
            }
            matched.push(idx);
        }
        if self.curated_filter.is_ranked() {
            matched.sort_by_key(|&i| self.games[i].community_rank.unwrap_or(usize::MAX));
        }
        self.filtered_indices = matched;
    }

    pub fn selected_games(&self) -> Vec<&Game> {
        self.games
            .iter()
            .filter(|g| self.selection.contains(&g.title))
            .collect()
    }

    pub fn selected_cd_count(&self) -> usize {
        self.games
            .iter()
            .filter(|g| self.selection.contains(&g.title) && g.has_cd)
            .count()
    }

    pub fn all_shown_selected(&self) -> bool {
        !self.filtered_indices.is_empty()
            && self
                .filtered_indices
                .iter()
                .all(|&i| self.selection.contains(&self.games[i].title))
    }

    pub fn select_shown(&mut self) {
        let first_idx = self.filtered_indices.first().copied();
        for &i in &self.filtered_indices {
            self.selection.insert(self.games[i].title.clone());
        }
        if self.settings.generate_readme_ans && self.previewed_game.is_none() {
            if let Some(idx) = first_idx {
                let g = self.games[idx].clone();
                self.load_ansi_preview(&g, false, false, false);
            }
        }
    }

    pub fn deselect_shown(&mut self) {
        for &i in &self.filtered_indices {
            self.selection.remove(&self.games[i].title);
        }
        if self.selection.is_empty() && self.show_selected_only {
            self.show_selected_only = false;
            self.filter_dirty = true;
        }
    }

    pub fn toggle_selection(&mut self, idx: usize) {
        let g = self.games[idx].clone();
        if self.selection.contains(&g.title) {
            self.selection.remove(&g.title);
        } else {
            self.selection.insert(g.title.clone());
            if self.settings.generate_readme_ans {
                self.load_ansi_preview(&g, false, false, false);
            }
        }
        if self.show_selected_only {
            self.filter_dirty = true;
        }
        self.request_direct_zip_estimate();
    }

    pub fn apply_starter_pack(&mut self, preset: StarterPackPreset) {
        self.selection.clear();
        let needles: &[&str] = match preset {
            StarterPackPreset::DosClassics10 => &[
                "DOOM (1993)",
                "Secret of Monkey Island, The (1990)",
                "Prince of Persia (1990)",
                "Commander Keen 4",
                "Day of the Tentacle (1993)",
                "SimCity 2000",
                "Civilization (1991)",
                "Lemmings (1991)",
                "Tyrian 2000",
                "Wolfenstein 3D (1992)",
            ],
            StarterPackPreset::LucasArts => &[
                "Secret of Monkey Island, The (1990)",
                "Monkey Island 2",
                "Day of the Tentacle (1993)",
                "Sam and Max Hit the Road (1993)",
                "Indiana Jones and the Fate of Atlantis (1992)",
                "Full Throttle (1995)",
                "Loom (1990)",
                "Grim Fandango",
                "Dig, The (1995)",
            ],
            StarterPackPreset::IdShooters => &[
                "Wolfenstein 3D (1992)",
                "DOOM (1993)",
                "DOOM II (1994)",
                "Final DOOM (1996)",
                "Heretic (1994)",
                "Hexen - Beyond Heretic (1995)",
                "Quake (1996)",
            ],
            StarterPackPreset::Top25Community => &[],
        };

        if preset == StarterPackPreset::Top25Community {
            let mut ranked: Vec<&Game> = self
                .games
                .iter()
                .filter(|g| g.community_rank.is_some())
                .collect();
            ranked.sort_by_key(|g| g.community_rank.unwrap_or(usize::MAX));
            for g in ranked.into_iter().take(25) {
                self.selection.insert(g.title.clone());
            }
        } else {
            for &needle in needles {
                let nl = needle.to_lowercase();
                if let Some(g) = self
                    .games
                    .iter()
                    .find(|g| g.search_title_lower == nl || g.search_title_lower.starts_with(&nl))
                {
                    self.selection.insert(g.title.clone());
                }
            }
        }
        self.pack_name = preset.pack_name().to_string();
        if self.settings.generate_readme_ans && !self.is_direct_zip_mode() {
            if let Some(first) = self.selected_games().first().cloned().cloned() {
                self.load_ansi_preview(&first, false, false, false);
            }
        }
        self.request_direct_zip_estimate();
    }

    pub fn apply_win3x_starter_pack(&mut self, preset: Win3xStarterPackPreset) {
        self.selection.clear();
        let picks: Vec<String> = match preset {
            Win3xStarterPackPreset::Win31Classics10 => {
                let targets: HashSet<&str> = [
                    "chch3x", "comixzon", "myst", "simc2k", "simtow", "civwin", "jezzball",
                    "skifree", "3dup", "rodent", "castwind", "cstime",
                ]
                .into_iter()
                .collect();
                let mut exact: Vec<String> = self
                    .games
                    .iter()
                    .filter(|g| targets.contains(g.search_dosname_lower.as_str()))
                    .map(|g| g.title.clone())
                    .take(10)
                    .collect();
                if exact.len() < 5 {
                    let mut ranked: Vec<&Game> = self.games.iter().collect();
                    ranked.sort_by_key(|g| g.community_rank.unwrap_or(usize::MAX));
                    exact = ranked.into_iter().take(10).map(|g| g.title.clone()).collect();
                }
                exact
            }
            Win3xStarterPackPreset::CdShowcase => {
                let mut cds: Vec<&Game> = self.games.iter().filter(|g| g.has_cd).collect();
                cds.sort_by_key(|g| g.community_rank.unwrap_or(usize::MAX));
                cds.into_iter().take(10).map(|g| g.title.clone()).collect()
            }
            Win3xStarterPackPreset::Top25Win3x => {
                let mut ranked: Vec<&Game> = self
                    .games
                    .iter()
                    .filter(|g| g.community_rank.is_some())
                    .collect();
                ranked.sort_by_key(|g| g.community_rank.unwrap_or(usize::MAX));
                ranked.into_iter().take(25).map(|g| g.title.clone()).collect()
            }
            Win3xStarterPackPreset::Top100Verified => {
                let mut top: Vec<&Game> = self.games.iter().filter(|g| g.in_top300_pack).collect();
                top.sort_by_key(|g| g.community_rank.unwrap_or(usize::MAX));
                top.into_iter().map(|g| g.title.clone()).collect()
            }
        };
        for t in picks {
            self.selection.insert(t);
        }
        self.pack_name = preset.pack_name().to_string();
        if self.settings.generate_readme_ans && !self.is_direct_zip_mode() {
            if let Some(first) = self.selected_games().first().cloned().cloned() {
                self.load_ansi_preview(&first, false, false, false);
            }
        }
        self.request_direct_zip_estimate();
    }

    pub fn effective_pack_name(&self) -> String {
        let trimmed = self.pack_name.trim();
        if !trimmed.is_empty() {
            return trimmed.to_string();
        }
        if self.selection.len() == 1 {
            if let Some(only) = self.selection.iter().next() {
                return split_title_and_year(only).0;
            }
        }
        if self.is_win3x_mode() {
            "eXoWin3x Pack".to_string()
        } else {
            "DOS Pack".to_string()
        }
    }

    pub fn sanitized_output_name(&self) -> String {
        let raw = self.effective_pack_name();
        let cleaned: String = raw
            .chars()
            .map(|c| {
                if "/:\\?%*|\"<>(),'".contains(c) {
                    '_'
                } else {
                    c
                }
            })
            .collect();
        let squashed: Vec<&str> = cleaned.split_whitespace().collect();
        let res = squashed.join("_");
        if res.is_empty() {
            "DOS_Pack".to_string()
        } else {
            res
        }
    }

    pub fn expected_pack_preview_path(&self) -> String {
        let out_disp = HostTools::display_path(&self.settings.output);
        let folder = self.sanitized_output_name();
        let sep = if cfg!(target_os = "windows") { "\\" } else { "/" };
        if self.is_direct_zip_mode() {
            if let Some(est) = &self.direct_zip_estimate {
                if !est.dest_games_dir.is_empty() {
                    return HostTools::display_path(&est.dest_games_dir);
                }
            }
            let sub = if self.is_win3x_mode() { "eXoWin3x" } else { "eXoDOS" };
            if HostTools::is_mister_sd_root(&self.settings.output) {
                return format!("{out_disp}{sep}games{sep}Z486{sep}{sub}{sep}");
            }
            return format!("{out_disp}{sep}direct_zip{sep}{folder}{sep}games{sep}Z486{sep}{sub}{sep}");
        }
        let sub = if self.is_win3x_mode() { "exowin3x" } else { "ao486" };
        format!("{out_disp}{sep}{sub}{sep}{folder}{sep}{folder}.vhd")
    }

    pub fn can_auto_generate_ai_ansi(&self) -> bool {
        match self.settings.ai_ansi_provider {
            AiAnsiProvider::Off => false,
            AiAnsiProvider::Gemini => !self.settings.ai_ansi_api_key.trim().is_empty(),
            AiAnsiProvider::AntigravityCli | AiAnsiProvider::LocalOpenAi => true,
        }
    }

    pub fn selected_games_needing_ai_count(&self) -> usize {
        if self.settings.regenerate_existing_ai_ansi_on_build {
            return self.selection.len();
        }
        self.games
            .iter()
            .filter(|g| {
                self.selection.contains(&g.title) && !self.ai_cached_slugs.contains(&g.ai_cache_slug)
            })
            .count()
    }

    pub fn refresh_environment(&mut self) {
        let mut items = Vec::new();
        let is_w3x = self.is_win3x_mode();
        let is_dz = self.is_direct_zip_mode();
        let mut w3x_needs_qemu = false;

        if is_w3x {
            // 1. eXoWin3x collection
            let norm_col = HostTools::normalize_win3x_collection_root(&self.settings.win3x_collection);
            let zips_opt = HostTools::win3x_collection_zips_dir(&self.settings.win3x_collection);
            let col_ok = !norm_col.is_empty() && zips_opt.is_some();
            items.push(PreflightItem {
                id: "win3xCollection",
                title: "eXoWin3x folder",
                ok: col_ok,
                detail: if col_ok {
                    HostTools::display_path(&norm_col)
                } else {
                    "Choose your main eXoWin3x folder (containing eXo\\eXoWin3x).".to_string()
                },
                technical_detail: zips_opt,
            });

            if !is_dz {
                // 2. MS-DOS 7.1 W3XSTART base
                let (boot_ok, boot_detail, boot_tech) =
                    HostTools::win3x_boot_base_status(&self.settings.dosassets, &self.settings.converter);
                w3x_needs_qemu = boot_detail.contains("Boot.img");
                items.push(PreflightItem {
                    id: "dos",
                    title: "MS-DOS 7.1 W3XSTART base",
                    ok: boot_ok,
                    detail: boot_detail,
                    technical_detail: boot_tech,
                });
            }
        } else {
            // 1. eXoDOS collection
            let norm_col = HostTools::normalize_collection_root(&self.settings.collection);
            let exo_path = Path::new(&norm_col).join("eXo").join("eXoDOS");
            let col_ok = !norm_col.is_empty() && exo_path.is_dir();
            items.push(PreflightItem {
                id: "collection",
                title: "eXoDOS folder",
                ok: col_ok,
                detail: if col_ok {
                    HostTools::display_path(&norm_col)
                } else {
                    "Choose your main eXoDOS folder (containing eXo\\eXoDOS).".to_string()
                },
                technical_detail: if col_ok {
                    Some(exo_path.to_string_lossy().to_string())
                } else {
                    None
                },
            });

            if !is_dz {
                // 2. DOS boot media
                match self.settings.dos_base {
                    DosBase::MsDos71 => {
                        if let Some(img) = HostTools::msdos71_boot_image(&self.settings.dosassets) {
                            let fname = Path::new(&img)
                                .file_name()
                                .and_then(|s| s.to_str())
                                .unwrap_or("Boot.img")
                                .to_string();
                            items.push(PreflightItem {
                                id: "dos",
                                title: "DOS 7.1 boot disk",
                                ok: true,
                                detail: fname,
                                technical_detail: Some(HostTools::display_path(&img)),
                            });
                        } else {
                            items.push(PreflightItem {
                                id: "dos",
                                title: "DOS 7.1 boot disk",
                                ok: false,
                                detail: "Choose your Windows 95 OSR2 Boot.img file (or switch DOS base to FreeDOS to test immediately).".to_string(),
                                technical_detail: None,
                            });
                        }
                    }
                    DosBase::FreeDos => {
                        if let Some(fd) = HostTools::freedos_assets_root(&self.settings.dosassets) {
                            items.push(PreflightItem {
                                id: "dos",
                                title: "FreeDOS boot files",
                                ok: true,
                                detail: "Built-in FreeDOS ready (no floppy needed)".to_string(),
                                technical_detail: Some(HostTools::display_path(&fd)),
                            });
                        } else {
                            items.push(PreflightItem {
                                id: "dos",
                                title: "FreeDOS boot files",
                                ok: false,
                                detail: "Choose a folder containing freedos/KERNEL.SYS.".to_string(),
                                technical_detail: None,
                            });
                        }
                    }
                    DosBase::MsDos622 => {
                        if let Some((root, cnt)) = HostTools::msdos622_boot_image(&self.settings.dosassets) {
                            items.push(PreflightItem {
                                id: "dos",
                                title: "MS-DOS 6.22 install disks",
                                ok: true,
                                detail: format!("{cnt} disk image(s) found (FAT16 · <= 1.9 GB)"),
                                technical_detail: Some(HostTools::display_path(&root)),
                            });
                        } else {
                            items.push(PreflightItem {
                                id: "dos",
                                title: "MS-DOS 6.22 install disks",
                                ok: false,
                                detail: "Choose your MS-DOS 6.22 Disk1–Disk3 .img/.ima files.".to_string(),
                                technical_detail: None,
                            });
                        }
                    }
                }
            }
        }

        // 3. Python + Disk tools (Direct-ZIP only needs Python!)
        let py = HostTools::find_python();
        let tools_ok = if is_dz {
            py.is_some()
        } else {
            let req_tools: &[&str] = if is_w3x && !w3x_needs_qemu {
                &["mformat", "mcopy", "mmd", "mattrib"]
            } else if is_w3x {
                HostTools::required_tools(DosBase::MsDos71)
            } else {
                HostTools::required_tools(self.settings.dos_base)
            };
            py.is_some() && req_tools.iter().all(|t| HostTools::locate(t).is_some())
        };
        let missing_desc = if is_dz {
            "Missing: Python 3.12".to_string()
        } else {
            let req_tools: &[&str] = if is_w3x && !w3x_needs_qemu {
                &["mformat", "mcopy", "mmd", "mattrib"]
            } else if is_w3x {
                HostTools::required_tools(DosBase::MsDos71)
            } else {
                HostTools::required_tools(self.settings.dos_base)
            };
            let mut parts = Vec::new();
            if py.is_none() {
                parts.push("Python 3.12");
            }
            for t in req_tools {
                if HostTools::locate(t).is_none() {
                    parts.push(t);
                }
            }
            format!("Missing: {}", parts.join(", "))
        };
        items.push(PreflightItem {
            id: "tools",
            title: if is_dz { "Python runtime" } else { "Disk-imaging tools" },
            ok: tools_ok,
            detail: if tools_ok {
                if is_dz {
                    "Ready (no Boot.img, mtools, or QEMU needed).".to_string()
                } else {
                    "Python 3.12, mtools, and QEMU are ready.".to_string()
                }
            } else {
                missing_desc
            },
            technical_detail: py.map(|p| HostTools::display_path(&p)),
        });

        // 4. Converter engine
        let conv_ok = !self.settings.converter.is_empty()
            && Path::new(&self.settings.converter)
                .join("packcli/__main__.py")
                .is_file()
            && (!is_dz
                || Path::new(&self.settings.converter)
                    .join("packcli/direct_zip.py")
                    .is_file())
            && (!is_w3x
                || is_dz
                || Path::new(&self.settings.converter)
                    .join("scripts/win3x_pack_builder.py")
                    .is_file());
        items.push(PreflightItem {
            id: "converter",
            title: "ExoDOSConverter engine",
            ok: conv_ok,
            detail: if conv_ok {
                HostTools::display_path(&self.settings.converter)
            } else {
                "Locate ExoDOSConverter folder in Settings.".to_string()
            },
            technical_detail: None,
        });

        self.preflight = items;
        self.detected_destinations = HostTools::detect_device_destinations();
        self.detected_mister_sd_roots = HostTools::detect_mister_sd_roots();
        self.request_direct_zip_estimate();
    }

    pub fn all_preflight_ok(&self) -> bool {
        !self.preflight.is_empty() && self.preflight.iter().all(|p| p.ok)
    }

    pub fn needs_tool_setup(&self) -> bool {
        self.preflight
            .iter()
            .find(|p| p.id == "tools")
            .map(|p| !p.ok)
            .unwrap_or(false)
    }

    pub fn can_build(&self) -> bool {
        !self.running && !self.selection.is_empty() && self.all_preflight_ok()
    }

    // ========================================================================
    // Live ANSI + Box Art Preview
    // ========================================================================

    pub fn load_ansi_preview(
        &mut self,
        game: &Game,
        open_modal: bool,
        ai_enhance: bool,
        clear_ai_cache: bool,
    ) {
        self.previewed_game = Some(game.clone());
        if open_modal {
            self.show_preview_modal = true;
        }
        let active_col = self.active_collection_path();
        let cache_key = format!("{}|{}|{}", self.settings.collection_mode.raw(), game.title, active_col);
        if !ai_enhance && !clear_ai_cache {
            if let Some(cached) = self.preview_cache.get(&cache_key) {
                self.previewed_game_title = Some(cached.title.clone());
                self.preview_is_ai = cached.is_ai_enhanced;
                self.preview_box_path = cached.box_art_path.clone();
                self.preview_box_tex = None;
                self.preview_box_loading_path = None;
                self.preview_loading = false;
                self.preview_ai_enhancing = false;
                self.preview_error = None;
                // Textures will be refreshed on next paint via cached images? Better: store flag or pass ctx.
                // Since we don't have ctx here, clear textures so ui_main uploads from cache!
                self.preview_art_tex = None;
                self.preview_meta_tex = None;
                return;
            }
        }

        if ai_enhance {
            if self.settings.ai_ansi_provider == AiAnsiProvider::Off {
                self.preview_error =
                    Some("Enable Antigravity CLI, Gemini API, or Local LLM in Settings first.".to_string());
                return;
            }
            if self.settings.ai_ansi_provider == AiAnsiProvider::Gemini
                && self.settings.ai_ansi_api_key.trim().is_empty()
            {
                self.preview_error = Some("Add your Gemini API key in Settings first.".to_string());
                return;
            }
        }

        let Some(python) = HostTools::find_python() else {
            self.previewed_game_title = Some(game.title.clone());
            self.preview_error = Some("Python runtime not found to generate ANSI preview.".to_string());
            return;
        };
        let script = Path::new(&self.settings.converter).join("mistereadmeans.py");
        if !script.is_file() {
            self.previewed_game_title = Some(game.title.clone());
            self.preview_error = Some(format!("mistereadmeans.py not found in {}", self.settings.converter));
            return;
        }

        self.preview_req_id += 1;
        let req_id = self.preview_req_id;
        self.previewed_game_title = Some(game.title.clone());
        self.preview_loading = !ai_enhance;
        self.preview_ai_enhancing = ai_enhance;
        self.preview_error = None;

        let conv_dir = self.settings.converter.clone();
        let col_root = active_col;
        let platform_arg = self.settings.collection_mode.platform_arg().to_string();
        let title_arg = game.title.clone();
        let dosname_arg = game.dosname.clone();
        let year_arg = game.year.clone().unwrap_or_default();
        let genres_arg = game.genres.join("; ");
        let slug = game.ai_cache_slug.clone();
        let provider_arg = self.settings.ai_ansi_provider.raw().to_string();
        let api_key_arg = self.settings.ai_ansi_api_key.trim().to_string();
        let model_arg = {
            let m = self.settings.ai_ansi_model.trim();
            if m.is_empty() {
                self.settings.ai_ansi_provider.default_model().to_string()
            } else {
                m.to_string()
            }
        };
        let endpoint_arg = self.settings.ai_ansi_endpoint.trim().to_string();
        let layout_arg = self.settings.ai_ansi_layout.raw().to_string();
        let title_style_arg = self.settings.ai_ansi_title_style.raw().to_string();
        let tx = self.tx.clone();

        thread::spawn(move || {
            let mut cmd = Command::new(&python);
            configure_no_window(&mut cmd);
            cmd.arg(&script)
                .arg("--title")
                .arg(&title_arg)
                .arg("--dosname")
                .arg(&dosname_arg)
                .arg("--collection")
                .arg(&col_root)
                .arg("--platform")
                .arg(&platform_arg)
                .arg("--year")
                .arg(&year_arg)
                .arg("--genres")
                .arg(&genres_arg);
            if clear_ai_cache {
                cmd.arg("--clear-ai-cache");
            }
            if ai_enhance {
                cmd.args([
                    "--ai-enhance",
                    "--ai-provider",
                    &provider_arg,
                    "--ai-api-key",
                    &api_key_arg,
                    "--ai-model",
                    &model_arg,
                    "--ai-endpoint",
                    &endpoint_arg,
                    "--ai-layout",
                    &layout_arg,
                    "--ai-title-style",
                    &title_style_arg,
                ]);
            }
            cmd.current_dir(&conv_dir)
                .env("PATH", HostTools::path_environment())
                .env("PYTHONPATH", &conv_dir)
                .stdout(Stdio::piped())
                .stderr(Stdio::piped());

            match cmd.output() {
                Ok(out) if out.status.success() => {
                    if let Ok(val) = serde_json::from_slice::<serde_json::Value>(&out.stdout) {
                        let art_b64 = val.get("art_b64").and_then(|v| v.as_str()).unwrap_or("");
                        let meta_b64 = val.get("metadata_b64").and_then(|v| v.as_str()).unwrap_or("");
                        if let (Ok(art_bytes), Ok(meta_bytes)) = (B64.decode(art_b64), B64.decode(meta_b64)) {
                            let art = render_ansi(&art_bytes, 80, 25);
                            let meta = render_ansi(&meta_bytes, 80, 25);
                            let resolved_title = val
                                .get("title")
                                .and_then(|v| v.as_str())
                                .unwrap_or(&title_arg)
                                .to_string();
                            let is_ai = val.get("is_ai_enhanced").and_then(|v| v.as_bool()).unwrap_or(false);
                            let box_art_path = val
                                .get("box_art_path")
                                .and_then(|v| v.as_str())
                                .map(|s| s.trim().to_string())
                                .filter(|s| !s.is_empty());
                            let _ = tx.send(BgEvent::PreviewReady {
                                req_id,
                                cache_key,
                                slug,
                                clear_ai: clear_ai_cache,
                                title: resolved_title,
                                is_ai,
                                art,
                                meta,
                                box_art_path,
                            });
                            return;
                        }
                    }
                    let _ = tx.send(BgEvent::PreviewError {
                        req_id,
                        message: "Could not decode ANSI preview JSON output.".to_string(),
                    });
                }
                Ok(out) => {
                    let err = String::from_utf8_lossy(&out.stderr);
                    let last = err.lines().last().unwrap_or("Preview generator failed.").trim().to_string();
                    let _ = tx.send(BgEvent::PreviewError { req_id, message: last });
                }
                Err(e) => {
                    let _ = tx.send(BgEvent::PreviewError {
                        req_id,
                        message: format!("Could not run Python: {e}"),
                    });
                }
            }
        });
    }

    pub fn ensure_box_art_loaded(&mut self) {
        if self.preview_box_tex.is_some() {
            return;
        }
        let Some(path) = self.preview_box_path.clone() else {
            return;
        };
        if self.preview_box_loading_path.as_deref() == Some(path.as_str()) {
            return;
        }
        self.preview_box_loading_path = Some(path.clone());
        let tx = self.tx.clone();
        thread::spawn(move || {
            if let Ok(img) = image::open(&path) {
                let rgba = img.to_rgba8();
                let size = [rgba.width() as usize, rgba.height() as usize];
                let ci = ColorImage::from_rgba_unmultiplied(size, rgba.as_raw());
                let _ = tx.send(BgEvent::BoxArtReady { path, image: ci });
            }
        });
    }

    // ========================================================================
    // Pack Build + Optional AI Batch
    // ========================================================================

    pub fn start_build(&mut self) {
        if !self.can_build() {
            return;
        }
        self.save_settings();
        let Some(python) = HostTools::find_python() else {
            self.build_outcome = BuildOutcome::Failed("Python 3.12 runtime not found.".to_string());
            return;
        };

        let is_w3x = self.is_win3x_mode();
        let is_dz = self.is_direct_zip_mode();
        let picked_games: Vec<Game> = self.selected_games().into_iter().cloned().collect();
        let pack_name = self.effective_pack_name();
        let launcher = if !is_w3x
            && picked_games.len() == 1
            && self.settings.single_game_launch_mode == SingleGameLaunchMode::Direct
        {
            "auto"
        } else {
            "mymenu"
        };
        let build_dosassets = if is_w3x {
            if !self.settings.dosassets.trim().is_empty() {
                self.settings.dosassets.clone()
            } else {
                HostTools::managed_dosassets_root().to_string_lossy().to_string()
            }
        } else {
            match self.settings.dos_base {
                DosBase::FreeDos => HostTools::freedos_assets_root(&self.settings.dosassets)
                    .unwrap_or_else(|| self.settings.dosassets.clone()),
                DosBase::MsDos622 => HostTools::msdos622_boot_image(&self.settings.dosassets)
                    .map(|(r, _)| r)
                    .unwrap_or_else(|| self.settings.dosassets.clone()),
                DosBase::MsDos71 => {
                    if !self.settings.dosassets.trim().is_empty() {
                        self.settings.dosassets.clone()
                    } else {
                        HostTools::managed_dosassets_root().to_string_lossy().to_string()
                    }
                }
            }
        };

        let recipe_yaml = self.build_recipe_yaml(&pack_name, &picked_games, launcher, &build_dosassets);
        let recipe_path = std::env::temp_dir().join(format!(
            "exodos-toolkit-recipe-{}.yaml",
            std::process::id()
        ));
        if let Err(e) = fs::write(&recipe_path, &recipe_yaml) {
            self.build_outcome = BuildOutcome::Failed(format!("Could not write recipe YAML: {e}"));
            return;
        }

        self.running = true;
        self.log.clear();
        self.log_expanded = true;
        self.copy_status = None;
        self.cancel_flag.store(false, Ordering::SeqCst);
        self.build_outcome = BuildOutcome::Running("Preparing pack build…".to_string());

        let header = if is_dz {
            format!(
                "Pack: {} ({} {})\nTarget: MiSTer FPGA — {} Direct-ZIP Core (z486 + MiSTer_exo)\nMode: Untouched .zip + {}/dosbox.conf (cache: {} GB)\nDestination: {}\n\n",
                pack_name,
                picked_games.len(),
                if picked_games.len() == 1 { "game" } else { "games" },
                if is_w3x { "eXoWin3x" } else { "eXoDOS" },
                if is_w3x { "!win3x" } else { "!dos" },
                self.settings.direct_zip_cache_gb,
                self.expected_pack_preview_path(),
            )
        } else if is_w3x {
            format!(
                "Pack: {} ({} {})\nTarget: MiSTer FPGA — eXoWin3x / z486 (S3 Vision864 + SB16)\nMode: Windows 3.1 FAT32 VHD (MS-DOS 7.1 W3XSTART + MyMenu)\n\n",
                pack_name,
                picked_games.len(),
                if picked_games.len() == 1 { "game" } else { "games" },
            )
        } else {
            format!(
                "Pack: {} ({} {})\nTarget: {}\nMode: {}\n{} · {} · ~{}% free space\n\n",
                pack_name,
                picked_games.len(),
                if picked_games.len() == 1 { "game" } else { "games" },
                self.settings.target_core.title(),
                if launcher == "auto" {
                    "Direct boot (keeps sound menu)"
                } else {
                    "MyMenu multi-game launcher"
                },
                self.settings.dos_base.short_label(),
                self.settings.audio_mode.short_label(),
                self.settings.save_buffer_percent,
            )
        };
        self.log.push_str(&header);

        let do_ai_batch = !is_dz
            && self.settings.generate_readme_ans
            && self.settings.auto_generate_ai_ansi_on_build
            && self.can_auto_generate_ai_ansi();
        let regen_ai = self.settings.regenerate_existing_ai_ansi_on_build;
        let conv_dir = self.settings.converter.clone();
        let col_root = self.active_collection_path();
        let dos_col_root = HostTools::normalize_collection_root(&self.settings.collection);
        let w3x_col_root = HostTools::normalize_win3x_collection_root(&self.settings.win3x_collection);
        let platform_arg = self.settings.collection_mode.platform_arg().to_string();
        let out_dir = self.settings.output.clone();
        let dosforge_src = HostTools::dosforge_source();
        let ai_provider = self.settings.ai_ansi_provider;
        let ai_api_key = self.settings.ai_ansi_api_key.trim().to_string();
        let ai_model = {
            let m = self.settings.ai_ansi_model.trim();
            if m.is_empty() {
                ai_provider.default_model().to_string()
            } else {
                m.to_string()
            }
        };
        let ai_endpoint = self.settings.ai_ansi_endpoint.trim().to_string();
        let ai_layout = self.settings.ai_ansi_layout.raw().to_string();
        let ai_title_style = self.settings.ai_ansi_title_style.raw().to_string();

        let tx = self.tx.clone();
        let cancel_flag = self.cancel_flag.clone();
        let active_pid = self.active_child_pid.clone();

        thread::spawn(move || {
            let py_sep = if cfg!(target_os = "windows") { ";" } else { ":" };
            let pythonpath = format!("{conv_dir}{py_sep}{dosforge_src}");

            // Optional Phase 1: AI ANSI batch generation
            if do_ai_batch {
                let script = Path::new(&conv_dir).join("mistereadmeans.py");
                if script.is_file() {
                    let manifest: Vec<serde_json::Value> = picked_games
                        .iter()
                        .map(|g| {
                            serde_json::json!({
                                "title": g.title,
                                "dosname": g.dosname,
                                "year": g.year.clone().unwrap_or_default(),
                                "genres": g.genres.join("; "),
                                "regenerate": regen_ai,
                            })
                        })
                        .collect();
                    let batch_path = std::env::temp_dir().join(format!(
                        "exodos-ai-batch-{}.json",
                        std::process::id()
                    ));
                    if fs::write(&batch_path, serde_json::to_vec(&manifest).unwrap_or_default()).is_ok() {
                        let _ = tx.send(BgEvent::LogLine(format!(
                            "=== AI ANSI Art Batch Generation ({} games · {} · {}) ===\n",
                            picked_games.len(),
                            ai_provider.short_title(),
                            ai_model
                        )));
                        let _ = tx.send(BgEvent::BuildPhase("Generating AI ANSI art…".to_string()));
                        let mut cmd = Command::new(&python);
                        configure_no_window(&mut cmd);
                        cmd.args([
                            "-u",
                            &script.to_string_lossy(),
                            "--batch-file",
                            &batch_path.to_string_lossy(),
                            "--workers",
                            "4",
                            "--collection",
                            &col_root,
                            "--platform",
                            &platform_arg,
                            "--ai-provider",
                            ai_provider.raw(),
                            "--ai-api-key",
                            &ai_api_key,
                            "--ai-model",
                            &ai_model,
                            "--ai-endpoint",
                            &ai_endpoint,
                            "--ai-layout",
                            &ai_layout,
                            "--ai-title-style",
                            &ai_title_style,
                        ])
                        .current_dir(&conv_dir)
                        .env("PATH", HostTools::path_environment())
                        .env("PYTHONPATH", &conv_dir)
                        .stdout(Stdio::piped())
                        .stderr(Stdio::null());

                        if let Ok(mut child) = cmd.spawn() {
                            *active_pid.lock().unwrap() = Some(child.id());
                            if let Some(stdout) = child.stdout.take() {
                                let reader = BufReader::new(stdout);
                                for line in reader.lines().map_while(Result::ok) {
                                    if cancel_flag.load(Ordering::SeqCst) {
                                        let _ = child.kill();
                                        break;
                                    }
                                    if let Ok(v) = serde_json::from_str::<serde_json::Value>(&line) {
                                        let ev = v.get("event").and_then(|x| x.as_str()).unwrap_or("");
                                        let title = v.get("title").and_then(|x| x.as_str()).unwrap_or("");
                                        match ev {
                                            "reused" => {
                                                let _ = tx.send(BgEvent::LogLine(format!(
                                                    "  {title} — reusing cached AI ANSI art\n"
                                                )));
                                            }
                                            "started" => {
                                                let _ = tx.send(BgEvent::BuildPhase(format!(
                                                    "Generating AI ANSI art: {title}…"
                                                )));
                                            }
                                            "done" => {
                                                let slug = v
                                                    .get("slug")
                                                    .and_then(|x| x.as_str())
                                                    .unwrap_or("")
                                                    .to_string();
                                                let art = v
                                                    .get("art_b64")
                                                    .and_then(|x| x.as_str())
                                                    .and_then(|b| B64.decode(b).ok())
                                                    .map(|bytes| render_ansi(&bytes, 80, 25));
                                                let meta = v
                                                    .get("metadata_b64")
                                                    .and_then(|x| x.as_str())
                                                    .and_then(|b| B64.decode(b).ok())
                                                    .map(|bytes| render_ansi(&bytes, 80, 25));
                                                let box_art = v
                                                    .get("box_art_path")
                                                    .and_then(|x| x.as_str())
                                                    .map(|s| s.trim().to_string())
                                                    .filter(|s| !s.is_empty());
                                                let _ = tx.send(BgEvent::LogLine(format!(
                                                    "  ✓ Generated AI art for {title}\n"
                                                )));
                                                let _ = tx.send(BgEvent::AiBatchGameDone {
                                                    title: title.to_string(),
                                                    slug,
                                                    art,
                                                    meta,
                                                    box_art_path: box_art,
                                                });
                                            }
                                            "quota_exhausted" => {
                                                let _ = tx.send(BgEvent::LogLine(
                                                    "  ! AI quota limit reached — continuing to pack build with local TheDraw art.\n".to_string(),
                                                ));
                                            }
                                            "error" => {
                                                let em = v.get("error").and_then(|x| x.as_str()).unwrap_or("error");
                                                let _ = tx.send(BgEvent::LogLine(format!(
                                                    "  ! AI ANSI failed for {title}: {em}\n"
                                                )));
                                            }
                                            _ => {}
                                        }
                                    }
                                }
                            }
                            let _ = child.wait();
                            *active_pid.lock().unwrap() = None;
                        }
                        let _ = fs::remove_file(&batch_path);
                    }
                }
            }

            if cancel_flag.load(Ordering::SeqCst) {
                let _ = tx.send(BgEvent::BuildFinished {
                    exit_code: -1,
                    pack_dir: None,
                    vhd_path: None,
                    last_error: None,
                    cancelled: true,
                });
                return;
            }

            // Phase 2: packcli build
            let _ = tx.send(BgEvent::BuildPhase("Running ExoDOSConverter & dosforge…".to_string()));
            let mut cmd = Command::new(&python);
            configure_no_window(&mut cmd);
            cmd.args(["-u", "-m", "packcli", "build", "-f", &recipe_path.to_string_lossy()])
                .current_dir(&conv_dir)
                .env("PATH", HostTools::path_environment())
                .env("PYTHONPATH", &pythonpath)
                .env("MISTER_DOSFORGE_SRC", &dosforge_src)
                .env("EXODOS_COLLECTION", &dos_col_root)
                .env("EXOWIN3X_COLLECTION", &w3x_col_root)
                .env("DOSFORGE_DOSASSETS_DIR", &build_dosassets)
                .env("MISTER_PACK_OUT", &out_dir)
                .stdout(Stdio::piped())
                .stderr(Stdio::piped());

            let mut detected_pack_dir: Option<String> = None;
            let mut detected_vhd: Option<String> = None;
            let mut last_err: Option<String> = None;

            match cmd.spawn() {
                Ok(mut child) => {
                    *active_pid.lock().unwrap() = Some(child.id());
                    let tx_err = tx.clone();
                    let stderr_handle = child.stderr.take().map(|se| {
                        thread::spawn(move || {
                            let reader = BufReader::new(se);
                            for line in reader.lines().map_while(Result::ok) {
                                let _ = tx_err.send(BgEvent::LogLine(format!("{line}\n")));
                            }
                        })
                    });

                    if let Some(stdout) = child.stdout.take() {
                        let reader = BufReader::new(stdout);
                        for line in reader.lines().map_while(Result::ok) {
                            if cancel_flag.load(Ordering::SeqCst) {
                                let _ = child.kill();
                                break;
                            }
                            let trimmed = line.trim();
                            if let Some(rest) = trimmed.strip_prefix("PACK_DIR:") {
                                detected_pack_dir = Some(rest.trim().to_string());
                            } else if let Some(rest) = trimmed.strip_prefix("VHD:") {
                                detected_vhd = Some(rest.trim().to_string());
                            } else if trimmed.to_uppercase().contains("<ERROR>")
                                || trimmed.to_uppercase().starts_with("ERROR:")
                            {
                                last_err = Some(trimmed.replace("<ERROR>", "").trim().to_string());
                            }

                            if line.contains("] Copying ") || line.contains("] Reusing ") {
                                let _ = tx.send(BgEvent::BuildPhase(trimmed.to_string()));
                            } else if line.contains("Updating MiSTer downloader.ini") {
                                let _ = tx.send(BgEvent::BuildPhase("Updating downloader.ini & MiSTer.ini…".to_string()));
                            } else if line.contains("Loading metadatas") {
                                let _ = tx.send(BgEvent::BuildPhase("Loading eXoDOS metadata…".to_string()));
                            } else if line.contains("Preparing MS-DOS 7.1 W3XSTART") {
                                let _ = tx.send(BgEvent::BuildPhase("Preparing MS-DOS 7.1 W3XSTART boot base…".to_string()));
                            } else if line.contains("] Staging ") || line.contains("] Reusing staged ") || line.contains("[BATCH FLUSH]") {
                                let _ = tx.send(BgEvent::BuildPhase(trimmed.to_string()));
                            } else if line.contains("Generating MyMenu 80x25 ANSI") {
                                let _ = tx.send(BgEvent::BuildPhase("Generating MyMenu 80x25 ANSI art & metadata…".to_string()));
                            } else if line.contains("Creating ") && line.contains("FAT32 VHD") {
                                let _ = tx.send(BgEvent::BuildPhase("Creating MS-DOS 7.1 + Windows 3.1 FAT32 VHD…".to_string()));
                            } else if line.contains("Finalizing streaming FAT32 VHD") {
                                let _ = tx.send(BgEvent::BuildPhase("Finalizing streaming FAT32 VHD…".to_string()));
                            } else if line.contains("starting conversion") {
                                let _ = tx.send(BgEvent::BuildPhase("Converting game files and launch scripts…".to_string()));
                            } else if line.contains("Assembling MyMenu") {
                                let _ = tx.send(BgEvent::BuildPhase("Assembling MyMenu launcher…".to_string()));
                            } else if line.contains("dosforge create:") || line.contains("Building ao486 VHD") {
                                let _ = tx.send(BgEvent::BuildPhase("Building DOS VHD image on local SSD…".to_string()));
                            } else if line.contains("Copying finished pack to") {
                                let _ = tx.send(BgEvent::BuildPhase("Copying finished pack to destination…".to_string()));
                            }

                            let _ = tx.send(BgEvent::LogLine(format!("{line}\n")));
                        }
                    }

                    if let Some(h) = stderr_handle {
                        let _ = h.join();
                    }
                    let exit_code = child.wait().map(|s| s.code().unwrap_or(1)).unwrap_or(1);
                    *active_pid.lock().unwrap() = None;
                    let _ = tx.send(BgEvent::BuildFinished {
                        exit_code,
                        pack_dir: detected_pack_dir,
                        vhd_path: detected_vhd,
                        last_error: last_err,
                        cancelled: cancel_flag.load(Ordering::SeqCst),
                    });
                }
                Err(e) => {
                    let _ = tx.send(BgEvent::BuildFinished {
                        exit_code: 1,
                        pack_dir: None,
                        vhd_path: None,
                        last_error: Some(format!("Failed to start packcli: {e}")),
                        cancelled: false,
                    });
                }
            }
        });
    }

    pub fn cancel_build(&mut self) {
        self.cancel_flag.store(true, Ordering::SeqCst);
        if let Some(pid) = *self.active_child_pid.lock().unwrap() {
            #[cfg(target_os = "windows")]
            {
                let mut cmd = Command::new("taskkill");
                configure_no_window(&mut cmd);
                let _ = cmd.args(["/PID", &pid.to_string(), "/T", "/F"]).output();
            }
            #[cfg(not(target_os = "windows"))]
            {
                let _ = Command::new("kill").args(["-TERM", &pid.to_string()]).output();
            }
        }
    }

    pub fn copy_pack_to_destination(&mut self, pack_dir: String, dest_root: String) {
        if self.is_copying {
            return;
        }
        self.is_copying = true;
        self.copy_status = Some(format!("Copying pack to {}…", HostTools::display_path(&dest_root)));
        let tx = self.tx.clone();
        let conv_dir = self.settings.converter.clone();
        let py_bin = HostTools::find_python();
        let cache_gb = self.settings.direct_zip_cache_gb.max(4);
        let apply_ini = self.settings.direct_zip_configure_ini;
        thread::spawn(move || {
            let src = PathBuf::from(&pack_dir);
            let dst_base = PathBuf::from(&dest_root);
            let is_direct_zip_overlay =
                src.join("direct_zip_manifest.json").is_file() && src.join("games").is_dir();

            if is_direct_zip_overlay {
                let src_games = src.join("games");
                let dst_name_low = dst_base
                    .file_name()
                    .and_then(|n| n.to_str())
                    .unwrap_or("")
                    .to_lowercase();
                let copy_res = if dst_name_low == "z486" {
                    copy_dir_merge_skip_same_size(&src_games.join("Z486"), &dst_base)
                } else if dst_name_low == "games" {
                    copy_dir_merge_skip_same_size(&src_games, &dst_base)
                } else {
                    copy_dir_merge_skip_same_size(&src_games, &dst_base.join("games"))
                };
                match copy_res {
                    Ok(count) => {
                        let mut ini_note = "";
                        if apply_ini && HostTools::is_mister_sd_root(&dest_root) {
                            if let Some(py) = py_bin {
                                let mut cmd = Command::new(&py);
                                configure_no_window(&mut cmd);
                                cmd.args([
                                    "-m",
                                    "packcli",
                                    "direct-zip-apply-ini",
                                    "--sd-root",
                                    &dest_root,
                                    "--cache-gb",
                                    &cache_gb.to_string(),
                                ])
                                .current_dir(&conv_dir)
                                .env("PYTHONPATH", &conv_dir);
                                if let Ok(st) = cmd.status() {
                                    if st.success() {
                                        ini_note = " + updated downloader.ini & MiSTer.ini";
                                    }
                                }
                            }
                        }
                        let _ = tx.send(BgEvent::CopyStatus {
                            done: true,
                            message: format!(
                                "Copied {count} file(s) to {}{ini_note}",
                                HostTools::display_path(&dest_root)
                            ),
                        });
                    }
                    Err(e) => {
                        let _ = tx.send(BgEvent::CopyStatus {
                            done: true,
                            message: format!("Copy failed: {e}"),
                        });
                    }
                }
                return;
            }

            let pack_folder_name = src
                .file_name()
                .map(|n| n.to_os_string())
                .unwrap_or_else(|| std::ffi::OsString::from("DOS_Pack"));
            let dst = dst_base.join(pack_folder_name);
            match copy_dir_recursive(&src, &dst) {
                Ok(count) => {
                    let _ = tx.send(BgEvent::CopyStatus {
                        done: true,
                        message: format!(
                            "Copied {count} file(s) to {}",
                            HostTools::display_path(&dst.to_string_lossy())
                        ),
                    });
                }
                Err(e) => {
                    let _ = tx.send(BgEvent::CopyStatus {
                        done: true,
                        message: format!("Copy failed: {e}"),
                    });
                }
            }
        });
    }

    pub fn open_log_file(&self) {
        let dir = HostTools::logs_dir();
        let _ = fs::create_dir_all(&dir);
        let file = dir.join("last-build.log");
        let _ = fs::write(&file, &self.log);
        let _ = open::that(&file);
    }

    fn build_recipe_yaml(
        &self,
        name: &str,
        games: &[Game],
        launcher: &str,
        dosassets: &str,
    ) -> String {
        let q = |s: &str| format!("\"{}\"", s.replace('\\', "\\\\").replace('"', "\\\""));
        let is_w3x = self.is_win3x_mode();
        let is_dz = self.is_direct_zip_mode();
        let active_col = self.active_collection_path();
        let mut lines = vec![
            "# eXoDOS Toolkit recipe.".to_string(),
            format!("name: {}", q(name)),
            format!("collection_type: {}", self.settings.collection_mode.raw()),
            format!("output_format: {}", self.settings.output_format.raw()),
            format!("collection: {}", q(&active_col)),
            format!("output: {}", q(&self.settings.output)),
            format!("dosassets: {}", q(dosassets)),
            "games:".to_string(),
        ];
        for g in games {
            lines.push(format!("  - {}", q(&g.title)));
        }
        let include_qemm = !is_w3x
            && self.settings.include_qemm
            && self.settings.target_core.supports_386_memory_managers();
        lines.extend([
            "options:".to_string(),
            format!("  output_format: {}", self.settings.output_format.raw()),
            format!("  launcher: {launcher}"),
            format!(
                "  target: {}",
                if is_w3x {
                    "mister"
                } else {
                    self.settings.target_core.recipe_target()
                }
            ),
            format!(
                "  audio: {}",
                if is_w3x { "sb" } else { self.settings.audio_mode.raw() }
            ),
            format!(
                "  prefer_gus: {}",
                if !is_w3x && self.settings.audio_mode == AudioMode::Gus {
                    "true"
                } else {
                    "false"
                }
            ),
            format!(
                "  dos: {}",
                if is_w3x {
                    "msdos71"
                } else {
                    self.settings.dos_base.raw()
                }
            ),
            format!("  include_qemm: {}", if include_qemm { "true" } else { "false" }),
            format!(
                "  generate_readme_ans: {}",
                if self.settings.generate_readme_ans {
                    "true"
                } else {
                    "false"
                }
            ),
            format!(
                "  readme_preview_style: {}",
                self.settings.readme_preview_style.raw()
            ),
            format!(
                "  fullscreen_ansi: {}",
                if self.settings.mymenu_fullscreen_ansi {
                    "true"
                } else {
                    "false"
                }
            ),
            format!(
                "  overlay_delay: {}",
                self.settings.mymenu_overlay_delay_secs.max(0.5)
            ),
            format!("  save_buffer_percent: {}", self.settings.save_buffer_percent),
        ]);
        if is_dz {
            lines.push(format!(
                "  direct_zip_cache_gb: {}",
                self.settings.direct_zip_cache_gb.max(4)
            ));
            lines.push(format!(
                "  direct_zip_configure_ini: {}",
                if self.settings.direct_zip_configure_ini { "true" } else { "false" }
            ));
            lines.push(format!(
                "  direct_zip_skip_existing: {}",
                if self.settings.direct_zip_skip_existing { "true" } else { "false" }
            ));
            lines.push(format!(
                "  direct_zip_prune: {}",
                if self.settings.direct_zip_prune { "true" } else { "false" }
            ));
        }
        if is_w3x {
            lines.push(format!("  win3x_stream_vhd_mb: {}", self.settings.win3x_stream_vhd_mb));
            lines.push(format!(
                "  win3x_resume: {}",
                if self.settings.win3x_resume_build { "true" } else { "false" }
            ));
        }
        lines.join("\n") + "\n"
    }

    pub fn poll_background_events(&mut self, ctx: &egui::Context) {
        let mut any = false;
        while let Ok(ev) = self.rx.try_recv() {
            any = true;
            match ev {
                BgEvent::PreviewReady {
                    req_id,
                    cache_key,
                    slug,
                    clear_ai,
                    title,
                    is_ai,
                    art,
                    meta,
                    box_art_path,
                } => {
                    if is_ai {
                        self.ai_cached_slugs.insert(slug);
                    } else if clear_ai {
                        self.ai_cached_slugs.remove(&slug);
                    }
                    let cached = CachedPreview {
                        title: title.clone(),
                        is_ai_enhanced: is_ai,
                        art_image: art.clone(),
                        meta_image: meta.clone(),
                        box_art_path: box_art_path.clone(),
                    };
                    self.preview_cache.insert(cache_key, cached);
                    if req_id == self.preview_req_id {
                        self.previewed_game_title = Some(title);
                        self.preview_is_ai = is_ai;
                        self.preview_art_tex =
                            Some(ctx.load_texture("ansi_art", art, TextureOptions::NEAREST));
                        self.preview_meta_tex =
                            Some(ctx.load_texture("ansi_meta", meta, TextureOptions::NEAREST));
                        self.preview_box_tex = None;
                        self.preview_box_loading_path = None;
                        self.preview_box_path = box_art_path;
                        self.preview_loading = false;
                        self.preview_ai_enhancing = false;
                        self.preview_error = None;
                    }
                }
                BgEvent::PreviewError { req_id, message } => {
                    if req_id == self.preview_req_id {
                        self.preview_loading = false;
                        self.preview_ai_enhancing = false;
                        self.preview_error = Some(message);
                    }
                }
                BgEvent::BoxArtReady { path, image } => {
                    if self.preview_box_path.as_deref() == Some(path.as_str()) {
                        self.preview_box_tex =
                            Some(ctx.load_texture("box_art", image, TextureOptions::LINEAR));
                    }
                }
                BgEvent::LogLine(line) => {
                    self.log.push_str(&line);
                }
                BgEvent::BuildPhase(phase) => {
                    if self.running {
                        self.build_outcome = BuildOutcome::Running(phase);
                    }
                }
                BgEvent::AiBatchGameDone {
                    title,
                    slug,
                    art,
                    meta,
                    box_art_path,
                } => {
                    if !slug.is_empty() {
                        self.ai_cached_slugs.insert(slug);
                    }
                    if let (Some(art_img), Some(meta_img)) = (art, meta) {
                        let key = format!(
                            "{}|{}|{}",
                            self.settings.collection_mode.raw(),
                            title,
                            self.active_collection_path()
                        );
                        self.preview_art_tex = Some(ctx.load_texture(
                            "ansi_art",
                            art_img.clone(),
                            TextureOptions::NEAREST,
                        ));
                        self.preview_meta_tex = Some(ctx.load_texture(
                            "ansi_meta",
                            meta_img.clone(),
                            TextureOptions::NEAREST,
                        ));
                        self.preview_cache.insert(
                            key,
                            CachedPreview {
                                title: title.clone(),
                                is_ai_enhanced: true,
                                art_image: art_img,
                                meta_image: meta_img,
                                box_art_path: box_art_path.clone(),
                            },
                        );
                        self.previewed_game_title = Some(title);
                        self.preview_is_ai = true;
                        self.preview_box_path = box_art_path;
                        self.preview_box_tex = None;
                    }
                }
                BgEvent::BuildFinished {
                    exit_code,
                    pack_dir,
                    vhd_path,
                    last_error,
                    cancelled,
                } => {
                    self.running = false;
                    self.log.push_str(&format!("\nFinished with exit {exit_code}.\n"));
                    let log_dir = HostTools::logs_dir();
                    let _ = fs::create_dir_all(&log_dir);
                    let _ = fs::write(log_dir.join("last-build.log"), &self.log);

                    if cancelled {
                        self.build_outcome = BuildOutcome::Cancelled;
                    } else if exit_code == 0 {
                        let sub = if self.is_win3x_mode() { "exowin3x" } else { "ao486" };
                        let resolved_dir = pack_dir.unwrap_or_else(|| {
                            Path::new(&self.settings.output)
                                .join(sub)
                                .join(self.sanitized_output_name())
                                .to_string_lossy()
                                .to_string()
                        });
                        self.build_outcome = BuildOutcome::Succeeded {
                            pack_dir: resolved_dir,
                            vhd_path,
                        };
                        self.detected_destinations = HostTools::detect_device_destinations();
                        self.detected_mister_sd_roots = HostTools::detect_mister_sd_roots();
                        self.request_direct_zip_estimate();
                    } else {
                        self.build_outcome = BuildOutcome::Failed(
                            last_error.unwrap_or_else(|| format!("Pack build exited with code {exit_code}.")),
                        );
                    }
                }
                BgEvent::CopyStatus { done, message } => {
                    if done {
                        self.is_copying = false;
                    }
                    self.copy_status = Some(message);
                }
                BgEvent::DirectZipEstimateReady { req_id, estimate } => {
                    if req_id == self.direct_zip_est_req_id {
                        self.direct_zip_estimate = estimate;
                        self.direct_zip_estimating = false;
                    }
                }
            }
        }

        // Upload cached ANSI textures if we switched to a cached game
        if self.preview_art_tex.is_none() && !self.preview_loading {
            if let Some(g) = &self.previewed_game {
                let key = format!(
                    "{}|{}|{}",
                    self.settings.collection_mode.raw(),
                    g.title,
                    self.active_collection_path()
                );
                if let Some(cached) = self.preview_cache.get(&key) {
                    self.preview_art_tex = Some(ctx.load_texture(
                        "ansi_art",
                        cached.art_image.clone(),
                        TextureOptions::NEAREST,
                    ));
                    self.preview_meta_tex = Some(ctx.load_texture(
                        "ansi_meta",
                        cached.meta_image.clone(),
                        TextureOptions::NEAREST,
                    ));
                }
            }
        }

        if any
            || self.running
            || self.preview_loading
            || self.preview_ai_enhancing
            || self.is_copying
            || self.direct_zip_estimating
        {
            ctx.request_repaint_after(std::time::Duration::from_millis(60));
        }
    }
}

fn copy_dir_merge_skip_same_size(src: &Path, dst: &Path) -> std::io::Result<usize> {
    fs::create_dir_all(dst)?;
    let mut count = 0;
    for entry in fs::read_dir(src)? {
        let entry = entry?;
        let ty = entry.file_type()?;
        let dst_path = dst.join(entry.file_name());
        if ty.is_dir() {
            count += copy_dir_merge_skip_same_size(&entry.path(), &dst_path)?;
        } else if ty.is_file() {
            if let (Ok(sm), Ok(dm)) = (fs::metadata(entry.path()), fs::metadata(&dst_path)) {
                if sm.len() > 0 && sm.len() == dm.len() {
                    continue;
                }
            }
            fs::copy(entry.path(), dst_path)?;
            count += 1;
        }
    }
    Ok(count)
}

fn copy_dir_recursive(src: &Path, dst: &Path) -> std::io::Result<usize> {
    fs::create_dir_all(dst)?;
    let mut count = 0;
    for entry in fs::read_dir(src)? {
        let entry = entry?;
        let ty = entry.file_type()?;
        let dst_path = dst.join(entry.file_name());
        if ty.is_dir() {
            count += copy_dir_recursive(&entry.path(), &dst_path)?;
        } else if ty.is_file() {
            fs::copy(entry.path(), dst_path)?;
            count += 1;
        }
    }
    Ok(count)
}

pub fn format_num(n: usize) -> String {
    let s = n.to_string();
    let bytes = s.as_bytes();
    let mut out = String::with_capacity(s.len() + s.len() / 3);
    for (i, &b) in bytes.iter().enumerate() {
        if i > 0 && (bytes.len() - i) % 3 == 0 {
            out.push(',');
        }
        out.push(b as char);
    }
    out
}
