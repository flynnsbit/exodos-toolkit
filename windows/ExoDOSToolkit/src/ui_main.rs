//! Main split-view UI matching macOS `ContentView.swift` 1:1.

use crate::catalog::{
    format_bytes, CdFilterMode, CollectionMode, CuratedListFilter, DirectZipCachePreset, DosBase,
    HostTools, OutputFormat, ReadmePreviewStyle, SingleGameLaunchMode, StarterPackPreset,
    TargetCore, Win3xStarterPackPreset, Win3xStreamVhdSize,
};
use crate::model::{format_num, BuildOutcome, PackModel, PreviewTab};
use crate::theme::{
    self, badge_pill, filter_pill_button, inline_banner, mac_card, prominent_button, segmented_three,
    segmented_two,
};
use eframe::egui::{
    self, Color32, CornerRadius, Frame, Margin, RichText, ScrollArea, Stroke, Ui, Vec2,
};

pub fn draw_top_toolbar(ctx: &egui::Context, model: &mut PackModel) {
    egui::TopBottomPanel::top("macos_toolbar")
        .exact_height(42.0)
        .frame(
            Frame::NONE
                .fill(theme::BG_BAR)
                .stroke(Stroke::new(1.0_f32, theme::BORDER_DIVIDER))
                .inner_margin(Margin::symmetric(14, 6)),
        )
        .show(ctx, |ui| {
            ui.horizontal_centered(|ui| {
                ui.label(
                    RichText::new("eXoDOS Toolkit")
                        .size(14.0)
                        .strong()
                        .color(theme::TEXT_PRIMARY),
                );
                ui.label(
                    RichText::new("· MiSTer FPGA & Retro PC Pack Builder")
                        .size(12.0)
                        .color(theme::TEXT_SECONDARY),
                );
                ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                    if ui
                        .add(
                            egui::Button::new(RichText::new("Settings").size(12.0))
                                .fill(theme::BG_CONTROL)
                                .stroke(Stroke::new(1.0_f32, theme::BORDER_SUBTLE))
                                .corner_radius(CornerRadius::same(6)),
                        )
                        .on_hover_text("Configure folders, AI Artist, and advanced engine settings")
                        .clicked()
                    {
                        model.show_settings = true;
                    }
                    if ui
                        .add(
                            egui::Button::new(RichText::new("Setup Wizard").size(12.0))
                                .fill(theme::BG_CONTROL)
                                .stroke(Stroke::new(1.0_f32, theme::BORDER_SUBTLE))
                                .corner_radius(CornerRadius::same(6)),
                        )
                        .on_hover_text("Run the guided setup and configuration wizard")
                        .clicked()
                    {
                        model.show_wizard = true;
                        model.wizard_step = if model.needs_tool_setup() { 0 } else { 1 };
                    }
                });
            });
        });
}

pub fn draw_sidebar(ctx: &egui::Context, model: &mut PackModel) {
    egui::SidePanel::left("game_sidebar")
        .resizable(true)
        .default_width(340.0)
        .min_width(290.0)
        .max_width(440.0)
        .frame(
            Frame::NONE
                .fill(theme::BG_SIDEBAR)
                .stroke(Stroke::new(1.0_f32, theme::BORDER_DIVIDER)),
        )
        .show(ctx, |ui| {
            // 1. Sidebar Header
            Frame::NONE
                .fill(theme::BG_BAR)
                .inner_margin(Margin::symmetric(12, 10))
                .show(ui, |ui| {
                    ui.set_width(ui.available_width());
                    ui.spacing_mut().item_spacing.y = 8.0;

                    // Collection mode switcher (eXoDOS vs eXoWin3x)
                    let mut switch_to: Option<CollectionMode> = None;
                    ui.add_enabled_ui(!model.running, |ui| {
                        if let Some(is_w3x) =
                            segmented_two(ui, "eXoDOS", "eXoWin3x", model.is_win3x_mode())
                        {
                            switch_to = Some(if is_w3x {
                                CollectionMode::ExoWin3x
                            } else {
                                CollectionMode::ExoDos
                            });
                        }
                    });
                    if let Some(new_mode) = switch_to {
                        model.switch_collection_mode(new_mode);
                    }

                    // Search box
                    Frame::NONE
                        .fill(theme::BG_CONTROL)
                        .stroke(Stroke::new(1.0_f32, theme::BORDER_SUBTLE))
                        .corner_radius(CornerRadius::same(7))
                        .inner_margin(Margin::symmetric(8, 5))
                        .show(ui, |ui| {
                            ui.horizontal(|ui| {
                                ui.label(RichText::new("Q").size(11.0).color(theme::TEXT_TERTIARY));
                                let hint = if model.games.is_empty() {
                                    "Search games…".to_string()
                                } else {
                                    format!("Search {} games…", format_num(model.games.len()))
                                };
                                let resp = ui.add(
                                    egui::TextEdit::singleline(&mut model.query)
                                        .hint_text(hint)
                                        .frame(false)
                                        .desired_width(ui.available_width() - 20.0),
                                );
                                if resp.changed() {
                                    model.filter_dirty = true;
                                }
                                if !model.query.is_empty()
                                    && ui
                                        .add(
                                            egui::Button::new(
                                                RichText::new("x").size(11.0).color(theme::TEXT_SECONDARY),
                                            )
                                            .frame(false),
                                        )
                                        .clicked()
                                {
                                    model.query.clear();
                                    model.filter_dirty = true;
                                }
                            });
                        });

                    // Segmented All / Selected
                    let all_lbl = format!("All ({})", format_num(model.games.len()));
                    let sel_lbl = format!("Selected ({})", format_num(model.selection.len()));
                    if let Some(is_sel) = segmented_two(ui, &all_lbl, &sel_lbl, model.show_selected_only) {
                        model.show_selected_only = is_sel;
                        model.filter_dirty = true;
                    }

                    // Filter Pills Row: Top, Genres, Years, CD
                    ui.horizontal_wrapped(|ui| {
                        ui.spacing_mut().item_spacing = Vec2::new(6.0, 4.0);

                        // Top / Curated Menu
                        let top_active = model.curated_filter != CuratedListFilter::All;
                        let top_label = format!("* {} v", model.curated_filter.pill_title());
                        ui.menu_button(
                            RichText::new(top_label)
                                .size(11.5)
                                .color(if top_active { theme::ACCENT } else { theme::TEXT_PRIMARY }),
                            |ui| {
                                if model.is_win3x_mode() {
                                    let w3x_lists = [
                                        (CuratedListFilter::All, "All Games"),
                                        (CuratedListFilter::ExodosFavorites, "eXoWin3x Favorites"),
                                        (CuratedListFilter::MisterTop300, "Top 100 Verified Pack"),
                                        (CuratedListFilter::CommunityTop300, "Top Rated Win3.1"),
                                    ];
                                    for (i, (cf, label)) in w3x_lists.iter().enumerate() {
                                        if i == 1 {
                                            ui.separator();
                                        }
                                        let count = model.curated_counts.get(cf).copied().unwrap_or(0);
                                        let prefix = if model.curated_filter == *cf { "✓ " } else { "   " };
                                        if ui
                                            .button(format!("{prefix}{label} ({})", format_num(count)))
                                            .clicked()
                                        {
                                            model.curated_filter = *cf;
                                            model.filter_dirty = true;
                                            ui.close_menu();
                                        }
                                    }
                                } else {
                                    for (i, &cf) in CuratedListFilter::ALL.iter().enumerate() {
                                        if i == 1 || i == 5 {
                                            ui.separator();
                                        }
                                        let count = model.curated_counts.get(&cf).copied().unwrap_or(0);
                                        let prefix = if model.curated_filter == cf { "✓ " } else { "   " };
                                        if ui
                                            .button(format!("{}{} ({})", prefix, cf.menu_title(), format_num(count)))
                                            .clicked()
                                        {
                                            model.curated_filter = cf;
                                            model.filter_dirty = true;
                                            ui.close_menu();
                                        }
                                    }
                                }
                            },
                        );

                        // Genres Popover Button
                        let genre_lbl = if model.selected_genres.is_empty() {
                            "Genres".to_string()
                        } else if model.selected_genres.len() == 1 {
                            model.selected_genres.iter().next().cloned().unwrap_or_default()
                        } else {
                            format!("{} Genres", model.selected_genres.len())
                        };
                        if filter_pill_button(ui, &genre_lbl, !model.selected_genres.is_empty()).clicked() {
                            model.show_genres_popover = !model.show_genres_popover;
                            model.show_years_popover = false;
                        }

                        // Years Popover Button
                        let year_lbl = if model.selected_years.is_empty() {
                            "Years".to_string()
                        } else if model.selected_years.len() == 1 {
                            model.selected_years.iter().next().cloned().unwrap_or_default()
                        } else {
                            format!("{} Years", model.selected_years.len())
                        };
                        if filter_pill_button(ui, &year_lbl, !model.selected_years.is_empty()).clicked() {
                            model.show_years_popover = !model.show_years_popover;
                            model.show_genres_popover = false;
                        }

                        // CD Dropdown
                        let cd_active = model.cd_filter != CdFilterMode::All;
                        let cd_lbl = match model.cd_filter {
                            CdFilterMode::All => "CD v",
                            CdFilterMode::CdOnly => "CD Only v",
                            CdFilterMode::NoCd => "No CD v",
                        };
                        ui.menu_button(
                            RichText::new(cd_lbl)
                                .size(11.5)
                                .color(if cd_active { theme::ACCENT } else { theme::TEXT_PRIMARY }),
                            |ui| {
                                let total = model.games.len();
                                let cd_n = model.total_cd_games;
                                let non_cd = total.saturating_sub(cd_n);
                                for (mode, text) in [
                                    (CdFilterMode::All, format!("All Media ({})", format_num(total))),
                                    (CdFilterMode::CdOnly, format!("Games with CD ({})", format_num(cd_n))),
                                    (CdFilterMode::NoCd, format!("No CD / Floppy & HDD ({})", format_num(non_cd))),
                                ] {
                                    let p = if model.cd_filter == mode { "✓ " } else { "   " };
                                    if ui.button(format!("{p}{text}")).clicked() {
                                        model.cd_filter = mode;
                                        model.filter_dirty = true;
                                        ui.close_menu();
                                    }
                                }
                            },
                        );
                    });

                    // Active filter chips
                    if model.has_active_filters() {
                        let mut remove_genre: Option<String> = None;
                        let mut remove_year: Option<String> = None;
                        ui.horizontal_wrapped(|ui| {
                            ui.spacing_mut().item_spacing = Vec2::new(5.0, 4.0);
                            if model.curated_filter != CuratedListFilter::All {
                                if removable_chip(ui, model.curated_filter.menu_title()) {
                                    model.curated_filter = CuratedListFilter::All;
                                    model.filter_dirty = true;
                                }
                            }
                            if model.cd_filter != CdFilterMode::All {
                                let lbl = if model.cd_filter == CdFilterMode::CdOnly { "Has CD" } else { "No CD" };
                                if removable_chip(ui, lbl) {
                                    model.cd_filter = CdFilterMode::All;
                                    model.filter_dirty = true;
                                }
                            }
                            let mut genres_sorted: Vec<String> = model.selected_genres.iter().cloned().collect();
                            genres_sorted.sort();
                            for g in genres_sorted {
                                if removable_chip(ui, &g) {
                                    remove_genre = Some(g);
                                }
                            }
                            let mut years_sorted: Vec<String> = model.selected_years.iter().cloned().collect();
                            years_sorted.sort();
                            for y in years_sorted {
                                if removable_chip(ui, &y) {
                                    remove_year = Some(y);
                                }
                            }
                        });
                        if let Some(g) = remove_genre {
                            model.selected_genres.remove(&g);
                            model.filter_dirty = true;
                        }
                        if let Some(y) = remove_year {
                            model.selected_years.remove(&y);
                            model.filter_dirty = true;
                        }
                    }

                    // Count + Select All / Reset
                    model.recompute_filtered();
                    ui.horizontal(|ui| {
                        let count_str = if model.is_filtered_view() {
                            format!(
                                "{} of {} games",
                                format_num(model.filtered_indices.len()),
                                format_num(model.games.len())
                            )
                        } else if model.show_selected_only {
                            format!("{} in pack", format_num(model.selection.len()))
                        } else {
                            model.catalog_note.clone()
                        };
                        ui.label(RichText::new(count_str).size(11.0).color(theme::TEXT_SECONDARY));

                        ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                            if model.has_active_filters()
                                && ui
                                    .add(
                                        egui::Button::new(
                                            RichText::new("Reset").size(11.0).color(theme::TEXT_SECONDARY),
                                        )
                                        .frame(false),
                                    )
                                    .clicked()
                            {
                                model.clear_filters();
                            }
                            if model.is_filtered_view() && !model.filtered_indices.is_empty() {
                                if model.all_shown_selected() {
                                    if ui
                                        .add(
                                            egui::Button::new(
                                                RichText::new("Deselect All").size(11.0).color(theme::ACCENT),
                                            )
                                            .frame(false),
                                        )
                                        .clicked()
                                    {
                                        model.deselect_shown();
                                        model.request_direct_zip_estimate();
                                    }
                                } else if ui
                                    .add(
                                        egui::Button::new(
                                            RichText::new(format!("Select All ({})", model.filtered_indices.len()))
                                                .size(11.0)
                                                .color(theme::ACCENT),
                                        )
                                        .frame(false),
                                    )
                                    .clicked()
                                {
                                    model.select_shown();
                                    model.request_direct_zip_estimate();
                                }
                            }
                        });
                    });
                });

            ui.separator();

            // 2. Sidebar Footer pinned at bottom
            let footer_h = 34.0;
            let list_h = (ui.available_height() - footer_h - 4.0).max(80.0);

            // 3. Virtualized Game List
            model.recompute_filtered();
            let mut clicked_toggle: Option<usize> = None;
            let mut clicked_preview: Option<usize> = None;

            if model.games.is_empty() {
                ui.allocate_ui_with_layout(
                    Vec2::new(ui.available_width(), list_h),
                    egui::Layout::top_down(egui::Align::Center),
                    |ui| {
                        ui.add_space(48.0);
                        ui.label(RichText::new("Game Catalog Not Found").size(14.0).strong());
                        ui.label(
                            RichText::new("Point to ExoDOSConverter in Settings.")
                                .size(12.0)
                                .color(theme::TEXT_SECONDARY),
                        );
                        ui.add_space(8.0);
                        if ui.button("Open Settings…").clicked() {
                            model.show_settings = true;
                        }
                    },
                );
            } else if model.filtered_indices.is_empty() {
                ui.allocate_ui_with_layout(
                    Vec2::new(ui.available_width(), list_h),
                    egui::Layout::top_down(egui::Align::Center),
                    |ui| {
                        ui.add_space(48.0);
                        ui.label(RichText::new("No Matching Games").size(14.0).strong());
                        ui.add_space(6.0);
                        if ui.button("Reset Filters").clicked() {
                            model.query.clear();
                            model.clear_filters();
                            model.show_selected_only = false;
                            model.filter_dirty = true;
                        }
                    },
                );
            } else {
                let row_height = 26.0;
                let total_rows = model.filtered_indices.len();
                let show_rank = model.curated_filter.is_ranked();

                ScrollArea::vertical()
                    .id_salt("game_list_scroll")
                    .max_height(list_h)
                    .auto_shrink([false, false])
                    .show_rows(ui, row_height, total_rows, |ui, row_range| {
                        ui.spacing_mut().item_spacing.y = 2.0;
                        for row_idx in row_range {
                            let g_idx = model.filtered_indices[row_idx];
                            let g = &model.games[g_idx];
                            let is_sel = model.selection.contains(&g.title);
                            let is_prev = model.previewed_game_title.as_deref() == Some(g.title.as_str())
                                || model.previewed_game_title.as_deref() == Some(g.display_name.as_str());

                            let row_fill = if is_sel {
                                theme::ACCENT_FILL
                            } else {
                                Color32::TRANSPARENT
                            };
                            let frame_resp = Frame::NONE
                                .fill(row_fill)
                                .corner_radius(CornerRadius::same(5))
                                .inner_margin(Margin::symmetric(8, 3))
                                .show(ui, |ui| {
                                    ui.set_width(ui.available_width());
                                    ui.horizontal(|ui| {
                                        let check_lbl = if is_sel { "●" } else { "○" };
                                        let check_col = if is_sel {
                                            theme::ACCENT
                                        } else {
                                            theme::TEXT_TERTIARY
                                        };
                                        if ui
                                            .add(
                                                egui::Button::new(RichText::new(check_lbl).size(13.0).color(check_col))
                                                    .frame(false),
                                            )
                                            .clicked()
                                        {
                                            clicked_toggle = Some(g_idx);
                                        }

                                        if show_rank {
                                            if let Some(rank) = g.community_rank {
                                                ui.label(
                                                    RichText::new(format!("#{rank}"))
                                                        .size(10.5)
                                                        .strong()
                                                        .color(theme::TEXT_SECONDARY),
                                                );
                                            }
                                        }

                                        let title_btn = ui.add(
                                            egui::Button::new(
                                                RichText::new(&g.display_name)
                                                    .size(12.5)
                                                    .color(theme::TEXT_PRIMARY),
                                            )
                                            .frame(false)
                                            .truncate(),
                                        );
                                        if title_btn.clicked() {
                                            clicked_toggle = Some(g_idx);
                                        }

                                        ui.with_layout(
                                            egui::Layout::right_to_left(egui::Align::Center),
                                            |ui| {
                                                let eye_col = if is_prev {
                                                    theme::ACCENT
                                                } else {
                                                    theme::TEXT_TERTIARY
                                                };
                                                if ui
                                                    .add(
                                                        egui::Button::new(RichText::new("◉").size(11.5).color(eye_col))
                                                            .frame(false),
                                                    )
                                                    .on_hover_text("Preview MyMenu ANSI art")
                                                    .clicked()
                                                {
                                                    clicked_preview = Some(g_idx);
                                                }

                                                if let Some(yr) = &g.year {
                                                    ui.label(
                                                        RichText::new(yr)
                                                            .size(11.0)
                                                            .color(theme::TEXT_SECONDARY),
                                                    );
                                                }
                                                if g.has_cd {
                                                    ui.label(
                                                        RichText::new("CD")
                                                            .size(9.5)
                                                            .color(theme::TEXT_TERTIARY),
                                                    );
                                                }
                                            },
                                        );
                                    });
                                });
                            let _ = frame_resp;
                        }
                    });
            }

            if let Some(idx) = clicked_toggle {
                model.toggle_selection(idx);
            }
            if let Some(idx) = clicked_preview {
                let g = model.games[idx].clone();
                model.load_ansi_preview(&g, false, false, false);
            }

            // Footer
            ui.separator();
            Frame::NONE
                .fill(theme::BG_BAR)
                .inner_margin(Margin::symmetric(12, 7))
                .show(ui, |ui| {
                    ui.set_width(ui.available_width());
                    ui.horizontal(|ui| {
                        let txt = if model.selection.len() == 1 {
                            "1 game selected".to_string()
                        } else {
                            format!("{} games selected", format_num(model.selection.len()))
                        };
                        let col = if model.selection.is_empty() {
                            theme::TEXT_SECONDARY
                        } else {
                            theme::TEXT_PRIMARY
                        };
                        ui.label(RichText::new(txt).size(11.5).color(col));
                        ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                            if ui
                                .add_enabled(
                                    !model.selection.is_empty(),
                                    egui::Button::new(RichText::new("Clear").size(11.5)).frame(false),
                                )
                                .clicked()
                            {
                                model.selection.clear();
                                if model.show_selected_only {
                                    model.show_selected_only = false;
                                    model.filter_dirty = true;
                                }
                                model.request_direct_zip_estimate();
                            }
                        });
                    });
                });
        });

    // Floating Genre & Year filter popovers
    draw_filter_popovers(ctx, model);
}

fn removable_chip(ui: &mut Ui, label: &str) -> bool {
    let mut removed = false;
    Frame::NONE
        .fill(theme::ACCENT_FILL)
        .corner_radius(CornerRadius::same(10))
        .inner_margin(Margin::symmetric(7, 2))
        .show(ui, |ui| {
            ui.horizontal(|ui| {
                ui.spacing_mut().item_spacing.x = 4.0;
                ui.label(RichText::new(label).size(10.5).color(theme::ACCENT));
                if ui
                    .add(egui::Button::new(RichText::new("x").size(9.5).color(theme::ACCENT)).frame(false))
                    .clicked()
                {
                    removed = true;
                }
            });
        });
    removed
}

fn draw_filter_popovers(ctx: &egui::Context, model: &mut PackModel) {
    if model.show_genres_popover {
        let mut open = true;
        egui::Window::new("Genres")
            .open(&mut open)
            .collapsible(false)
            .resizable(false)
            .fixed_size(Vec2::new(280.0, 360.0))
            .show(ctx, |ui| {
                ui.horizontal(|ui| {
                    ui.add(
                        egui::TextEdit::singleline(&mut model.genre_search)
                            .hint_text("Filter genres…")
                            .desired_width(180.0),
                    );
                    if !model.selected_genres.is_empty() && ui.button("Clear").clicked() {
                        model.selected_genres.clear();
                        model.filter_dirty = true;
                    }
                });
                ui.add_space(4.0);
                let needle = model.genre_search.trim().to_lowercase();
                ScrollArea::vertical().max_height(290.0).show(ui, |ui| {
                    for (genre, count) in &model.available_genres {
                        if !needle.is_empty() && !genre.to_lowercase().contains(&needle) {
                            continue;
                        }
                        let mut checked = model.selected_genres.contains(genre);
                        ui.horizontal(|ui| {
                            if ui.checkbox(&mut checked, genre).changed() {
                                if checked {
                                    model.selected_genres.insert(genre.clone());
                                } else {
                                    model.selected_genres.remove(genre);
                                }
                                model.filter_dirty = true;
                            }
                            ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                                ui.label(
                                    RichText::new(format_num(*count))
                                        .size(11.0)
                                        .color(theme::TEXT_SECONDARY),
                                );
                            });
                        });
                    }
                });
            });
        if !open {
            model.show_genres_popover = false;
        }
    }

    if model.show_years_popover {
        let mut open = true;
        egui::Window::new("Release Years")
            .open(&mut open)
            .collapsible(false)
            .resizable(false)
            .fixed_size(Vec2::new(260.0, 360.0))
            .show(ctx, |ui| {
                ui.horizontal(|ui| {
                    for (lbl, start, end) in [
                        ("1980s", 1980, 1989),
                        ("90–94", 1990, 1994),
                        ("95–99", 1995, 1999),
                        ("2000+", 2000, 2099),
                    ] {
                        let matching: Vec<String> = model
                            .available_years
                            .iter()
                            .filter_map(|(y, _)| {
                                y.parse::<i32>()
                                    .ok()
                                    .filter(|&n| n >= start && n <= end)
                                    .map(|_| y.clone())
                            })
                            .collect();
                        let active = !matching.is_empty()
                            && matching.iter().all(|y| model.selected_years.contains(y));
                        if filter_pill_button(ui, lbl, active).clicked() {
                            if active {
                                for y in matching {
                                    model.selected_years.remove(&y);
                                }
                            } else {
                                for y in matching {
                                    model.selected_years.insert(y);
                                }
                            }
                            model.filter_dirty = true;
                        }
                    }
                });
                if !model.selected_years.is_empty() && ui.button("Clear Years").clicked() {
                    model.selected_years.clear();
                    model.filter_dirty = true;
                }
                ui.separator();
                ScrollArea::vertical().max_height(260.0).show(ui, |ui| {
                    for (yr, count) in &model.available_years {
                        let mut checked = model.selected_years.contains(yr);
                        ui.horizontal(|ui| {
                            if ui.checkbox(&mut checked, yr).changed() {
                                if checked {
                                    model.selected_years.insert(yr.clone());
                                } else {
                                    model.selected_years.remove(yr);
                                }
                                model.filter_dirty = true;
                            }
                            ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                                ui.label(
                                    RichText::new(format!("{} games", format_num(*count)))
                                        .size(11.0)
                                        .color(theme::TEXT_SECONDARY),
                                );
                            });
                        });
                    }
                });
            });
        if !open {
            model.show_years_popover = false;
        }
    }
}

pub fn draw_detail_pane(ctx: &egui::Context, model: &mut PackModel) {
    // Collapsible Build Log Drawer at bottom
    egui::TopBottomPanel::bottom("build_log_drawer")
        .frame(
            Frame::NONE
                .fill(theme::BG_BAR)
                .stroke(Stroke::new(1.0_f32, theme::BORDER_DIVIDER)),
        )
        .show(ctx, |ui| {
            Frame::NONE
                .inner_margin(Margin::symmetric(14, 7))
                .show(ui, |ui| {
                    ui.horizontal(|ui| {
                        let arrow = if model.log_expanded { "v" } else { ">" };
                        if ui
                            .add(
                                egui::Button::new(
                                    RichText::new(format!("{arrow}  Build Log"))
                                        .size(12.5)
                                        .strong()
                                        .color(theme::TEXT_PRIMARY),
                                )
                                .frame(false),
                            )
                            .clicked()
                        {
                            model.log_expanded = !model.log_expanded;
                        }
                        if model.running {
                            ui.label(RichText::new("●").size(10.0).color(theme::ACCENT));
                        } else if matches!(model.build_outcome, BuildOutcome::Failed(_)) {
                            ui.label(RichText::new("●").size(10.0).color(theme::RED));
                        } else if matches!(model.build_outcome, BuildOutcome::Succeeded { .. }) {
                            ui.label(RichText::new("●").size(10.0).color(theme::GREEN));
                        }
                        ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                            if !model.log.is_empty() {
                                if ui
                                    .add_enabled(!model.running, egui::Button::new("Clear").frame(false))
                                    .clicked()
                                {
                                    model.log.clear();
                                }
                                if ui.add(egui::Button::new("Copy").frame(false)).clicked() {
                                    ui.ctx().copy_text(model.log.clone());
                                }
                                if ui.add(egui::Button::new("Open Log").frame(false)).clicked() {
                                    model.open_log_file();
                                }
                            }
                        });
                    });
                });

            if model.log_expanded {
                ui.separator();
                Frame::NONE
                    .fill(theme::BG_LOG)
                    .inner_margin(Margin::same(10))
                    .show(ui, |ui| {
                        ScrollArea::vertical()
                            .id_salt("build_log_scroll")
                            .max_height(200.0)
                            .stick_to_bottom(true)
                            .show(ui, |ui| {
                                let text = if model.log.is_empty() {
                                    "Build details will appear here when you build a pack."
                                } else {
                                    model.log.as_str()
                                };
                                let col = if model.log.is_empty() {
                                    theme::TEXT_SECONDARY
                                } else {
                                    theme::TEXT_PRIMARY
                                };
                                ui.add(
                                    egui::Label::new(
                                        RichText::new(text).monospace().size(11.5).color(col),
                                    )
                                    .selectable(true),
                                );
                            });
                    });
            }
        });

    // Main scrollable cards area
    egui::CentralPanel::default()
        .frame(Frame::NONE.fill(theme::BG_WINDOW))
        .show(ctx, |ui| {
            ScrollArea::vertical()
                .id_salt("detail_scroll")
                .auto_shrink([false, false])
                .show(ui, |ui| {
                    Frame::NONE.inner_margin(Margin::same(20)).show(ui, |ui| {
                        let max_w = ui.available_width().min(840.0);
                        ui.set_max_width(max_w);
                        ui.spacing_mut().item_spacing.y = 14.0;

                        if let Some(err) = model.transient_error.clone() {
                            let mut dismiss = false;
                            inline_banner(ui, theme::ORANGE, "!", "Path Notice", &err, |ui| {
                                if ui.button("Dismiss").clicked() {
                                    dismiss = true;
                                }
                            });
                            if dismiss {
                                model.transient_error = None;
                            }
                        }

                        draw_pack_overview_card(ui, model);
                        draw_pack_output_card(ui, model);
                        if !model.is_direct_zip_mode() && model.settings.generate_readme_ans {
                            draw_ansi_preview_card(ui, model);
                        }
                        draw_readiness_card(ui, model);
                        draw_build_action_section(ui, model);
                        draw_build_result_banner(ui, model);
                    });
                });
        });
}

fn draw_pack_overview_card(ui: &mut Ui, model: &mut PackModel) {
    mac_card(ui, |ui| {
        ui.horizontal(|ui| {
            ui.label(RichText::new("Your Pack").size(15.0).strong());
            ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                let (lbl, col) = if model.selection.is_empty() {
                    ("No games picked".to_string(), theme::TEXT_SECONDARY)
                } else if model.is_direct_zip_mode() {
                    (
                        format!(
                            "Direct-ZIP SD · {} {}",
                            model.selection.len(),
                            if model.selection.len() == 1 { "Game" } else { "Games" }
                        ),
                        theme::TEAL,
                    )
                } else if model.is_win3x_mode() {
                    (
                        format!(
                            "Win 3.1 MyMenu · {} {}",
                            model.selection.len(),
                            if model.selection.len() == 1 { "Game" } else { "Games" }
                        ),
                        theme::PURPLE,
                    )
                } else if model.selection.len() == 1
                    && model.settings.single_game_launch_mode == SingleGameLaunchMode::Direct
                {
                    ("Direct Boot · Sound Menu Kept".to_string(), theme::ACCENT)
                } else {
                    (
                        format!(
                            "MyMenu · {} {}",
                            model.selection.len(),
                            if model.selection.len() == 1 { "Game" } else { "Games" }
                        ),
                        theme::INDIGO,
                    )
                };
                badge_pill(ui, &lbl, col);
            });
        });

        ui.add_space(4.0);

        if model.selection.is_empty() {
            ui.label(
                RichText::new("Pick one or more games from the list on the left — or jump right in with a 1-click starter pack:")
                    .size(12.5)
                    .color(theme::TEXT_SECONDARY),
            );
            ui.add_space(4.0);
            if model.is_win3x_mode() {
                let mut chosen_w3x = None;
                ui.horizontal_wrapped(|ui| {
                    for preset in Win3xStarterPackPreset::ALL {
                        if ui
                            .add(
                                egui::Button::new(RichText::new(preset.label()).size(11.5))
                                    .fill(theme::BG_CONTROL)
                                    .stroke(Stroke::new(1.0_f32, theme::BORDER_SUBTLE))
                                    .corner_radius(CornerRadius::same(6)),
                            )
                            .clicked()
                        {
                            chosen_w3x = Some(preset);
                        }
                    }
                });
                if let Some(p) = chosen_w3x {
                    model.apply_win3x_starter_pack(p);
                }
            } else {
                let mut chosen_preset = None;
                ui.horizontal_wrapped(|ui| {
                    for preset in StarterPackPreset::ALL {
                        if ui
                            .add(
                                egui::Button::new(RichText::new(preset.label()).size(11.5))
                                    .fill(theme::BG_CONTROL)
                                    .stroke(Stroke::new(1.0_f32, theme::BORDER_SUBTLE))
                                    .corner_radius(CornerRadius::same(6)),
                            )
                            .clicked()
                        {
                            chosen_preset = Some(preset);
                        }
                    }
                });
                if let Some(p) = chosen_preset {
                    model.apply_starter_pack(p);
                }
            }
        } else {
            let selected: Vec<(String, String)> = model
                .selected_games()
                .into_iter()
                .map(|g| (g.title.clone(), g.display_name.clone()))
                .collect();
            let shown_count = selected.len().min(12);
            let overflow = selected.len().saturating_sub(shown_count);
            let mut to_remove: Option<String> = None;

            ui.horizontal_wrapped(|ui| {
                ui.spacing_mut().item_spacing = Vec2::new(6.0, 6.0);
                for (title, display) in selected.iter().take(shown_count) {
                    Frame::NONE
                        .fill(theme::BG_CONTROL)
                        .stroke(Stroke::new(1.0_f32, theme::BORDER_SUBTLE))
                        .corner_radius(CornerRadius::same(6))
                        .inner_margin(Margin::symmetric(8, 4))
                        .show(ui, |ui| {
                            ui.horizontal(|ui| {
                                ui.label(RichText::new(display).size(12.0));
                                if ui
                                    .add(
                                        egui::Button::new(
                                            RichText::new("x").size(10.5).color(theme::TEXT_SECONDARY),
                                        )
                                        .frame(false),
                                    )
                                    .clicked()
                                {
                                    to_remove = Some(title.clone());
                                }
                            });
                        });
                }
            });
            if let Some(t) = to_remove {
                model.selection.remove(&t);
                model.request_direct_zip_estimate();
            }
            if overflow > 0 {
                ui.horizontal(|ui| {
                    ui.label(
                        RichText::new(format!("+{overflow} more games selected"))
                            .size(11.5)
                            .color(theme::TEXT_SECONDARY),
                    );
                    if ui
                        .add(
                            egui::Button::new(
                                RichText::new("View all in sidebar").size(11.5).color(theme::ACCENT),
                            )
                            .frame(false),
                        )
                        .clicked()
                    {
                        model.show_selected_only = true;
                        model.filter_dirty = true;
                    }
                });
            }

            ui.separator();
            let summary = if model.is_direct_zip_mode() {
                let conf_sub = if model.is_win3x_mode() { "!win3x" } else { "!dos" };
                let core_name = if model.is_win3x_mode() { "eXoWin3x" } else { "eXoDOS" };
                format!(
                    "Copies untouched {core_name} .zip archives and their {conf_sub}/<Game>/dosbox.conf configs straight to MiSTer SD layout — zero PC conversion, zero archive modification, ready for {core_name} core + MiSTer_exo."
                )
            } else if model.is_win3x_mode() {
                "Boots MS-DOS 7.1 (W3XSTART) into MyMenu with unified Windows 3.1 (S3 Vision864 + SB16 + Win32s/WinG/VFW/QT) and per-game _WININI isolation. External CD & floppy images are placed in cd/ and floppy/ beside the VHD.".to_string()
            } else if selected.len() == 1
                && model.settings.single_game_launch_mode == SingleGameLaunchMode::Direct
            {
                format!(
                    "Boots straight into {} and keeps its sound card menu. Any CD or floppy images are placed beside the VHD.",
                    selected[0].1
                )
            } else {
                "Boots into MyMenu with a README.ANS info page for each highlighted game. Any CD or floppy images are placed beside the VHD.".to_string()
            };
            ui.label(RichText::new(summary).size(12.0).color(theme::TEXT_SECONDARY));
        }

        ui.add_space(4.0);
        ui.horizontal_wrapped(|ui| {
            ui.spacing_mut().item_spacing.x = 12.0;
            let cd_count = model.selected_cd_count();
            let pills: Vec<String> = if model.is_direct_zip_mode() {
                vec![
                    if model.is_win3x_mode() {
                        "MiSTer eXoWin3x Direct-ZIP".to_string()
                    } else {
                        "MiSTer eXoDOS Direct-ZIP".to_string()
                    },
                    "Untouched .zip".to_string(),
                    "No Boot.img Needed".to_string(),
                    format!("Cache: {} GB", model.settings.direct_zip_cache_gb),
                ]
            } else if model.is_win3x_mode() {
                let mut v = vec![
                    "MiSTer z486 / eXoWin3x".to_string(),
                    "Win 3.1 + S3 Accel".to_string(),
                    "MS-DOS 7.1 FAT32".to_string(),
                ];
                if model.settings.win3x_stream_vhd_mb > 0 {
                    v.push(format!("{} GB Stream VHD", model.settings.win3x_stream_vhd_mb / 1024));
                }
                v
            } else {
                vec![
                    model.settings.target_core.short_label().to_string(),
                    model.settings.dos_base.short_label().to_string(),
                    model.settings.audio_mode.short_label().to_string(),
                    format!("~{}% Free Space", model.settings.save_buffer_percent),
                ]
            };
            for p in pills {
                ui.label(RichText::new(p).size(11.5).color(theme::TEXT_SECONDARY));
            }
            if !model.is_direct_zip_mode() && model.settings.generate_readme_ans {
                ui.label(
                    RichText::new(model.settings.readme_preview_style.short_label())
                        .size(11.5)
                        .color(theme::TEXT_SECONDARY),
                );
                if model.settings.auto_generate_ai_ansi_on_build && model.can_auto_generate_ai_ansi() {
                    ui.label(RichText::new("Auto AI Art").size(11.5).color(theme::PURPLE));
                }
            }
            if cd_count > 0 {
                ui.label(
                    RichText::new(format!(
                        "{cd_count} CD {}",
                        if cd_count == 1 { "Game" } else { "Games" }
                    ))
                    .size(11.5)
                    .color(theme::TEXT_SECONDARY),
                );
            }
        });

        // Live SD card archive size & free space meter in Direct-ZIP mode
        if model.is_direct_zip_mode() && !model.selection.is_empty() {
            ui.add_space(6.0);
            ui.separator();
            if model.direct_zip_estimating && model.direct_zip_estimate.is_none() {
                ui.horizontal(|ui| {
                    ui.spinner();
                    ui.label(
                        RichText::new("Calculating exact .zip archive sizes on disk…")
                            .size(11.5)
                            .color(theme::TEXT_SECONDARY),
                    );
                });
            } else if let Some(est) = &model.direct_zip_estimate {
                let tint = if !est.fits_copy {
                    theme::RED
                } else if est.fits_with_cache {
                    theme::TEAL
                } else {
                    theme::ORANGE
                };
                let bg = Color32::from_rgba_unmultiplied(tint.r(), tint.g(), tint.b(), 24);
                Frame::NONE
                    .fill(bg)
                    .corner_radius(CornerRadius::same(7))
                    .inner_margin(Margin::same(8))
                    .show(ui, |ui| {
                        ui.set_width(ui.available_width());
                        ui.vertical(|ui| {
                            ui.label(
                                RichText::new(format!(
                                    "Selected archives ({} matched): {}  ·  + {} GB cache = {} recommended SD space",
                                    est.matched_count,
                                    format_bytes(est.total_zip_bytes),
                                    est.cache_gb,
                                    format_bytes(est.recommended_total_bytes),
                                ))
                                .size(11.5)
                                .strong()
                                .color(theme::TEXT_PRIMARY),
                            );
                            ui.horizontal_wrapped(|ui| {
                                if est.already_present_count > 0 {
                                    ui.label(
                                        RichText::new(format!(
                                            "{} already on destination ({} new to copy)",
                                            est.already_present_count,
                                            format_bytes(est.bytes_to_copy),
                                        ))
                                        .size(11.0)
                                        .color(theme::TEAL),
                                    );
                                }
                                if let Some(free) = est.dest_free_bytes {
                                    let lbl = if est.is_direct_sd_target() {
                                        "SD card free"
                                    } else {
                                        "Destination free"
                                    };
                                    let col = if !est.fits_copy {
                                        theme::RED
                                    } else if est.fits_with_cache {
                                        theme::TEXT_SECONDARY
                                    } else {
                                        theme::ORANGE
                                    };
                                    ui.label(
                                        RichText::new(format!("{lbl}: {}", format_bytes(free)))
                                            .size(11.0)
                                            .color(col),
                                    );
                                }
                            });
                            if est.missing_count > 0 {
                                ui.label(
                                    RichText::new(format!(
                                        "{} selected {} no .zip in your collection folder (eXo Lite / not downloaded) and will be skipped.",
                                        est.missing_count,
                                        if est.missing_count == 1 { "game has" } else { "games have" }
                                    ))
                                    .size(11.0)
                                    .color(theme::ORANGE),
                                );
                            }
                            if est.oversized_fat32_count > 0 {
                                ui.label(
                                    RichText::new(format!(
                                        "{} archive(s) exceed 4 GB (ZIP64) — format your MiSTer SD card as exFAT.",
                                        est.oversized_fat32_count
                                    ))
                                    .size(11.0)
                                    .color(theme::TEXT_SECONDARY),
                                );
                            }
                        });
                    });
            }
        }
    });
}

fn draw_pack_output_card(ui: &mut Ui, model: &mut PackModel) {
    mac_card(ui, |ui| {
        ui.label(RichText::new("Pack Output").size(15.0).strong());
        ui.add_space(6.0);

        let mut changed_settings = false;
        let mut refresh_env = false;
        let mut refresh_dz_est = false;
        let mut switch_fmt: Option<OutputFormat> = None;

        let is_direct_sd_target = model
            .direct_zip_estimate
            .as_ref()
            .map(|e| e.is_direct_sd_target())
            .unwrap_or_else(|| HostTools::is_mister_sd_root(&model.settings.output));

        egui::Grid::new("pack_output_grid")
            .num_columns(2)
            .spacing(Vec2::new(14.0, 10.0))
            .show(ui, |ui| {
                // Output format switcher
                ui.with_layout(egui::Layout::right_to_left(egui::Align::TOP), |ui| {
                    ui.set_min_width(110.0);
                    ui.label(RichText::new("Output format").color(theme::TEXT_SECONDARY));
                });
                ui.vertical(|ui| {
                    let is_dz = model.is_direct_zip_mode();
                    ui.add_enabled_ui(!model.running, |ui| {
                        ui.allocate_ui(Vec2::new(340.0, 26.0), |ui| {
                            if let Some(dz_picked) =
                                segmented_two(ui, "Bootable VHD", "MiSTer Direct-ZIP SD", is_dz)
                            {
                                switch_fmt = Some(if dz_picked {
                                    OutputFormat::DirectZip
                                } else {
                                    OutputFormat::Vhd
                                });
                            }
                        });
                    });
                    let note = if is_dz {
                        "Curates untouched .zip archives + dosbox.conf + downloader.ini / MiSTer.ini onto your MiSTer SD card (no Boot.img or PC conversion)."
                    } else {
                        "Builds a bootable FAT32/FAT16 .vhd disk image with MyMenu & external CD/floppy folders."
                    };
                    ui.label(RichText::new(note).size(11.0).color(theme::TEXT_SECONDARY));
                });
                ui.end_row();

                if !model.is_direct_zip_mode() || !is_direct_sd_target {
                    // Pack name
                    ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                        ui.set_min_width(110.0);
                        ui.label(RichText::new("Pack name").color(theme::TEXT_SECONDARY));
                    });
                    ui.horizontal(|ui| {
                        let hint = model.effective_pack_name();
                        ui.add(
                            egui::TextEdit::singleline(&mut model.pack_name)
                                .hint_text(hint)
                                .desired_width(320.0),
                        );
                        if !model.pack_name.is_empty() && ui.button("x").clicked() {
                            model.pack_name.clear();
                        }
                    });
                    ui.end_row();
                }

                if model.is_direct_zip_mode() {
                    // Direct-ZIP Target core
                    ui.with_layout(egui::Layout::right_to_left(egui::Align::TOP), |ui| {
                        ui.label(RichText::new("Target core").color(theme::TEXT_SECONDARY));
                    });
                    ui.vertical(|ui| {
                        let core_title = if model.is_win3x_mode() {
                            "MiSTer FPGA — eXoWin3x Direct-ZIP Core (z486 + MiSTer_exo)"
                        } else {
                            "MiSTer FPGA — eXoDOS Direct-ZIP Core (z486 + MiSTer_exo)"
                        };
                        ui.label(RichText::new(core_title).size(12.5).strong());
                        ui.label(
                            RichText::new("Loads unmodified .zip archives directly from F12 -> IDE 0-0 with lazy Ctrl+F4 multi-CD swapping & persistent per-game saves.")
                                .size(11.0)
                                .color(theme::TEXT_SECONDARY),
                        );
                    });
                    ui.end_row();

                    // Cache budget
                    ui.with_layout(egui::Layout::right_to_left(egui::Align::TOP), |ui| {
                        ui.label(RichText::new("Cache budget").color(theme::TEXT_SECONDARY));
                    });
                    ui.vertical(|ui| {
                        let mut cur_cache =
                            DirectZipCachePreset::from_gb(model.settings.direct_zip_cache_gb);
                        ui.add_enabled_ui(!model.running, |ui| {
                            egui::ComboBox::from_id_salt("dz_cache_combo")
                                .selected_text(cur_cache.title())
                                .width(260.0)
                                .show_ui(ui, |ui| {
                                    for p in DirectZipCachePreset::ALL {
                                        if ui.selectable_value(&mut cur_cache, p, p.title()).changed() {
                                            model.settings.direct_zip_cache_gb = p.gb();
                                            changed_settings = true;
                                            refresh_dz_est = true;
                                        }
                                    }
                                });
                        });
                        ui.label(
                            RichText::new("LRU budget written to MiSTer.ini for /media/fat/cache/ extracted games & CDs.")
                                .size(11.0)
                                .color(theme::TEXT_SECONDARY),
                        );
                    });
                    ui.end_row();

                    // SD options
                    ui.with_layout(egui::Layout::right_to_left(egui::Align::TOP), |ui| {
                        ui.label(RichText::new("SD options").color(theme::TEXT_SECONDARY));
                    });
                    ui.vertical(|ui| {
                        if ui
                            .add_enabled(
                                !model.running,
                                egui::Checkbox::new(
                                    &mut model.settings.direct_zip_configure_ini,
                                    "Auto-configure downloader.ini & MiSTer.ini (backs up .bak first; writes snippets when staging)",
                                ),
                            )
                            .changed()
                        {
                            changed_settings = true;
                        }
                        if ui
                            .add_enabled(
                                !model.running,
                                egui::Checkbox::new(
                                    &mut model.settings.direct_zip_skip_existing,
                                    "Skip already-copied .zip files with matching size (fast incremental update)",
                                ),
                            )
                            .changed()
                        {
                            changed_settings = true;
                        }
                        if ui
                            .add_enabled(
                                !model.running,
                                egui::Checkbox::new(
                                    &mut model.settings.direct_zip_prune,
                                    "Remove unselected .zip files in destination folder (mirror selection; preserves base ZIPs)",
                                ),
                            )
                            .changed()
                        {
                            changed_settings = true;
                        }
                    });
                    ui.end_row();
                } else if model.is_win3x_mode() {
                    // Target core (fixed for eXoWin3x)
                    ui.with_layout(egui::Layout::right_to_left(egui::Align::TOP), |ui| {
                        ui.label(RichText::new("Target core").color(theme::TEXT_SECONDARY));
                    });
                    ui.vertical(|ui| {
                        ui.label(
                            RichText::new("MiSTer FPGA — eXoWin3x / z486 (S3 Vision864 + SB16)")
                                .size(12.5)
                                .strong(),
                        );
                        ui.label(
                            RichText::new("FAT32 MS-DOS 7.1 (W3XSTART patched) with unified C:\\WINDOWS\\, 8.3 C:\\W3X\\<GAME>\\ isolation, and external cd/ mounting via IMGTRY.")
                                .size(11.0)
                                .color(theme::TEXT_SECONDARY),
                        );
                    });
                    ui.end_row();

                    // Streaming VHD sizing & resume
                    ui.with_layout(egui::Layout::right_to_left(egui::Align::TOP), |ui| {
                        ui.label(RichText::new("VHD sizing").color(theme::TEXT_SECONDARY));
                    });
                    ui.vertical(|ui| {
                        let mut cur_sz = Win3xStreamVhdSize::from_mb(model.settings.win3x_stream_vhd_mb);
                        ui.add_enabled_ui(!model.running, |ui| {
                            egui::ComboBox::from_id_salt("win3x_vhd_size_combo")
                                .selected_text(cur_sz.title())
                                .width(320.0)
                                .show_ui(ui, |ui| {
                                    for sz in Win3xStreamVhdSize::ALL {
                                        if ui.selectable_value(&mut cur_sz, sz, sz.title()).changed() {
                                            model.settings.win3x_stream_vhd_mb = sz.mb();
                                            changed_settings = true;
                                        }
                                    }
                                });
                        });
                        if ui
                            .add_enabled(
                                !model.running,
                                egui::Checkbox::new(
                                    &mut model.settings.win3x_resume_build,
                                    "Resume interrupted build (reuse staged games / streaming VHD progress)",
                                ),
                            )
                            .changed()
                        {
                            changed_settings = true;
                        }
                    });
                    ui.end_row();
                } else {
                    // Target hardware
                    ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                        ui.label(RichText::new("Target hardware").color(theme::TEXT_SECONDARY));
                    });
                    egui::ComboBox::from_id_salt("target_core_combo")
                        .selected_text(model.settings.target_core.title())
                        .width(320.0)
                        .show_ui(ui, |ui| {
                            for core in TargetCore::ALL {
                                if ui
                                    .selectable_value(&mut model.settings.target_core, core, core.title())
                                    .changed()
                                {
                                    if !core.supports_386_memory_managers() {
                                        model.settings.include_qemm = false;
                                    }
                                    changed_settings = true;
                                }
                            }
                        });
                    ui.end_row();

                    // DOS base
                    ui.with_layout(egui::Layout::right_to_left(egui::Align::TOP), |ui| {
                        ui.label(RichText::new("DOS base").color(theme::TEXT_SECONDARY));
                    });
                    ui.vertical(|ui| {
                        egui::ComboBox::from_id_salt("dos_base_combo")
                            .selected_text(model.settings.dos_base.menu_title())
                            .width(320.0)
                            .show_ui(ui, |ui| {
                                for base in DosBase::ALL {
                                    if ui
                                        .selectable_value(&mut model.settings.dos_base, base, base.menu_title())
                                        .changed()
                                    {
                                        changed_settings = true;
                                        refresh_env = true;
                                    }
                                }
                            });
                        ui.label(
                            RichText::new(model.settings.dos_base.note())
                                .size(11.0)
                                .color(theme::TEXT_SECONDARY),
                        );
                    });
                    ui.end_row();
                }

                if !model.is_direct_zip_mode() && model.settings.generate_readme_ans {
                    // Default preview
                    ui.with_layout(egui::Layout::right_to_left(egui::Align::TOP), |ui| {
                        ui.label(RichText::new("Default preview").color(theme::TEXT_SECONDARY));
                    });
                    ui.vertical(|ui| {
                        let is_meta = model.settings.readme_preview_style == ReadmePreviewStyle::Metadata;
                        ui.allocate_ui(Vec2::new(260.0, 26.0), |ui| {
                            if let Some(meta) = segmented_two(ui, "90s ANSI Art", "Metadata Card", is_meta) {
                                model.settings.readme_preview_style = if meta {
                                    ReadmePreviewStyle::Metadata
                                } else {
                                    ReadmePreviewStyle::Art
                                };
                                changed_settings = true;
                            }
                        });
                        ui.label(
                            RichText::new(model.settings.readme_preview_style.summary())
                                .size(11.0)
                                .color(theme::TEXT_SECONDARY),
                        );
                        let fs_lbl = format!(
                            "Fullscreen 80x25 ANSI Showcase ({}s auto-hiding game list)",
                            model.settings.mymenu_overlay_delay_secs
                        );
                        if ui
                            .add_enabled(
                                !model.running,
                                egui::Checkbox::new(&mut model.settings.mymenu_fullscreen_ansi, fs_lbl),
                            )
                            .changed()
                        {
                            changed_settings = true;
                        }
                    });
                    ui.end_row();

                    // AI ANSI art
                    ui.with_layout(egui::Layout::right_to_left(egui::Align::TOP), |ui| {
                        ui.label(RichText::new("AI ANSI art").color(theme::TEXT_SECONDARY));
                    });
                    ui.vertical(|ui| {
                        if ui
                            .add_enabled(
                                !model.running,
                                egui::Checkbox::new(
                                    &mut model.settings.auto_generate_ai_ansi_on_build,
                                    "Auto-generate AI art for all selected games on build",
                                ),
                            )
                            .changed()
                        {
                            changed_settings = true;
                        }
                        if model.settings.auto_generate_ai_ansi_on_build {
                            if ui
                                .add_enabled(
                                    !model.running,
                                    egui::Checkbox::new(
                                        &mut model.settings.regenerate_existing_ai_ansi_on_build,
                                        "Regenerate games that already have AI art",
                                    ),
                                )
                                .changed()
                            {
                                changed_settings = true;
                            }
                            if !model.can_auto_generate_ai_ansi() {
                                ui.label(
                                    RichText::new("Configure an AI Artist provider in Settings to enable auto-generation.")
                                        .size(11.0)
                                        .color(theme::ORANGE),
                                );
                            } else if !model.selection.is_empty() {
                                let to_gen = model.selected_games_needing_ai_count();
                                let msg = if to_gen == 0 {
                                    format!(
                                        "All {} selected games already have AI art cached.",
                                        model.selection.len()
                                    )
                                } else {
                                    format!(
                                        "Will generate AI art for {to_gen} of {} selected games via {} ({}).",
                                        model.selection.len(),
                                        model.settings.ai_ansi_provider.short_title(),
                                        model.settings.ai_ansi_layout.short_label()
                                    )
                                };
                                ui.label(RichText::new(msg).size(11.0).color(theme::TEXT_SECONDARY));
                            }
                        }
                    });
                    ui.end_row();
                }

                // Save packs to / Export to
                ui.with_layout(egui::Layout::right_to_left(egui::Align::TOP), |ui| {
                    ui.label(
                        RichText::new(if model.is_direct_zip_mode() {
                            "Export to"
                        } else {
                            "Save packs to"
                        })
                        .color(theme::TEXT_SECONDARY),
                    );
                });
                ui.vertical(|ui| {
                    ui.horizontal(|ui| {
                        let hint = if model.is_direct_zip_mode() {
                            "Choose MiSTer SD card or staging folder…"
                        } else {
                            "Choose output folder…"
                        };
                        if ui
                            .add(
                                egui::TextEdit::singleline(&mut model.settings.output)
                                    .hint_text(hint)
                                    .desired_width(360.0),
                            )
                            .changed()
                        {
                            changed_settings = true;
                            refresh_dz_est = true;
                        }
                        if ui.button("Choose…").clicked() {
                            let dlg_title = if model.is_direct_zip_mode() {
                                "Select MiSTer SD card root or Direct-ZIP staging folder"
                            } else {
                                "Select where finished DOS packs will be saved"
                            };
                            if let Some(folder) = rfd::FileDialog::new()
                                .set_title(dlg_title)
                                .pick_folder()
                            {
                                model.settings.output = folder.to_string_lossy().to_string();
                                changed_settings = true;
                                refresh_dz_est = true;
                            }
                        }
                        if ui
                            .add_enabled(!model.settings.output.trim().is_empty(), egui::Button::new("Open"))
                            .clicked()
                        {
                            HostTools::reveal_in_file_manager(&model.settings.output);
                        }
                    });
                    if model.is_direct_zip_mode() && !model.detected_mister_sd_roots.is_empty() {
                        let sd_roots = model.detected_mister_sd_roots.clone();
                        ui.horizontal_wrapped(|ui| {
                            ui.label(
                                RichText::new("Mounted MiSTer SD:")
                                    .size(11.0)
                                    .color(theme::TEXT_SECONDARY),
                            );
                            for sd in sd_roots {
                                if ui
                                    .add_enabled(
                                        !model.running,
                                        egui::Button::new(
                                            RichText::new(HostTools::display_path(&sd)).size(11.0),
                                        ),
                                    )
                                    .clicked()
                                {
                                    model.settings.output = sd;
                                    changed_settings = true;
                                    refresh_dz_est = true;
                                }
                            }
                        });
                    }
                    let preview_lbl = if model.is_direct_zip_mode() {
                        if is_direct_sd_target {
                            format!("Direct to MiSTer SD -> {}", model.expected_pack_preview_path())
                        } else {
                            format!("Staging SD overlay -> {}", model.expected_pack_preview_path())
                        }
                    } else {
                        format!("Creates {} (plus cd/ if needed)", model.expected_pack_preview_path())
                    };
                    ui.label(
                        RichText::new(preview_lbl)
                            .size(11.0)
                            .color(theme::TEXT_SECONDARY),
                    );
                });
                ui.end_row();
            });

        if let Some(fmt) = switch_fmt {
            model.switch_output_format(fmt);
        }
        if changed_settings {
            model.save_settings();
        }
        if refresh_env {
            model.refresh_environment();
        } else if refresh_dz_est {
            model.request_direct_zip_estimate();
        }
    });
}

fn draw_ansi_preview_card(ui: &mut Ui, model: &mut PackModel) {
    mac_card(ui, |ui| {
        ui.horizontal(|ui| {
            ui.label(RichText::new("MyMenu ANSI Preview").size(15.0).strong());
            if let Some(title) = &model.previewed_game_title {
                ui.label(
                    RichText::new(format!("· {title}"))
                        .size(12.5)
                        .color(theme::TEXT_SECONDARY),
                );
            }
            ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                if ui
                    .button("Expand")
                    .on_hover_text("Open full-size ANSI / Box Art preview")
                    .clicked()
                {
                    if model.previewed_game.is_none() {
                        if let Some(g) = pick_sample_game(model) {
                            model.load_ansi_preview(&g, true, false, false);
                        }
                    } else {
                        model.show_preview_modal = true;
                    }
                }
                let sel_idx = match model.preview_tab {
                    PreviewTab::Readme => 0,
                    PreviewTab::Readme2 => 1,
                    PreviewTab::BoxArt => 2,
                };
                if let Some(new_idx) =
                    segmented_three(ui, ["README.ANS", "README2.ANS", "Box Art"], sel_idx)
                {
                    model.preview_tab = match new_idx {
                        0 => PreviewTab::Readme,
                        1 => PreviewTab::Readme2,
                        _ => PreviewTab::BoxArt,
                    };
                    if model.preview_tab == PreviewTab::BoxArt {
                        model.ensure_box_art_loaded();
                    }
                }
            });
        });

        ui.add_space(6.0);

        if model.preview_loading || model.preview_ai_enhancing {
            Frame::NONE
                .fill(Color32::BLACK)
                .stroke(Stroke::new(1.0_f32, Color32::from_white_alpha(30)))
                .corner_radius(CornerRadius::same(8))
                .inner_margin(Margin::same(24))
                .show(ui, |ui| {
                    ui.set_width(ui.available_width());
                    ui.horizontal(|ui| {
                        ui.spinner();
                        let msg = if model.preview_ai_enhancing {
                            format!(
                                "AI Master ANSI Artist is crafting custom 90s art for {}…",
                                model.previewed_game_title.as_deref().unwrap_or("game")
                            )
                        } else {
                            format!(
                                "Rendering 90s TheDraw ANSI for {}…",
                                model.previewed_game_title.as_deref().unwrap_or("game")
                            )
                        };
                        ui.label(RichText::new(msg).color(theme::TEXT_SECONDARY));
                    });
                });
        } else if model.preview_tab == PreviewTab::BoxArt && model.previewed_game_title.is_some() {
            model.ensure_box_art_loaded();
            if let Some(tex) = &model.preview_box_tex {
                let avail_w = ui.available_width() - 16.0;
                let sz = tex.size_vec2();
                let scale = (avail_w / sz.x.max(1.0)).min(320.0 / sz.y.max(1.0)).min(1.0);
                Frame::NONE
                    .fill(Color32::BLACK)
                    .stroke(Stroke::new(1.0_f32, Color32::from_white_alpha(30)))
                    .corner_radius(CornerRadius::same(8))
                    .inner_margin(Margin::same(8))
                    .show(ui, |ui| {
                        ui.set_width(ui.available_width());
                        ui.vertical_centered(|ui| {
                            if ui
                                .add(egui::Image::new((tex.id(), sz * scale)).sense(egui::Sense::click()))
                                .clicked()
                            {
                                model.show_preview_modal = true;
                            }
                        });
                    });
            } else {
                Frame::NONE
                    .fill(Color32::BLACK)
                    .corner_radius(CornerRadius::same(8))
                    .inner_margin(Margin::same(24))
                    .show(ui, |ui| {
                        ui.set_width(ui.available_width());
                        ui.vertical_centered(|ui| {
                            let box_head = if model.is_win3x_mode() {
                                "No Box Art Found in eXoWin3x"
                            } else {
                                "No Box Art Found in eXoDOS"
                            };
                            let box_hint = if model.is_win3x_mode() {
                                "Mount your eXoWin3x drive with Images/Windows 3x/Box - Front/ to view original cover art."
                            } else {
                                "Mount your eXoDOS drive with Images/MS-DOS/Box - Front/ to view original cover art."
                            };
                            ui.label(RichText::new(box_head).strong());
                            ui.label(
                                RichText::new(box_hint)
                                    .size(11.5)
                                    .color(theme::TEXT_SECONDARY),
                            );
                        });
                    });
            }
            draw_preview_footer(ui, model);
        } else {
            let show_art = match model.preview_tab {
                PreviewTab::Readme => model.settings.readme_preview_style == ReadmePreviewStyle::Art,
                PreviewTab::Readme2 => model.settings.readme_preview_style != ReadmePreviewStyle::Art,
                PreviewTab::BoxArt => false,
            };
            let tex_opt = if show_art {
                model.preview_art_tex.as_ref()
            } else {
                model.preview_meta_tex.as_ref()
            };

            if let Some(tex) = tex_opt {
                let avail_w = (ui.available_width() - 16.0).max(320.0);
                let disp_h = avail_w * (400.0 / 640.0);
                Frame::NONE
                    .fill(Color32::BLACK)
                    .stroke(Stroke::new(1.0_f32, Color32::from_white_alpha(30)))
                    .corner_radius(CornerRadius::same(8))
                    .inner_margin(Margin::same(8))
                    .show(ui, |ui| {
                        ui.set_width(ui.available_width());
                        if ui
                            .add(
                                egui::Image::new((tex.id(), Vec2::new(avail_w, disp_h)))
                                    .sense(egui::Sense::click()),
                            )
                            .clicked()
                        {
                            model.show_preview_modal = true;
                        }
                    });
                draw_preview_footer(ui, model);
            } else {
                ui.horizontal(|ui| {
                    ui.vertical(|ui| {
                        ui.label(RichText::new("See the exact CP437 VGA ANSI art that will ship in your VHD.").size(12.5));
                        ui.label(
                            RichText::new("Click the preview dot on any game on the left, or click Preview Sample.")
                                .size(11.5)
                                .color(theme::TEXT_SECONDARY),
                        );
                    });
                    ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                        if ui.button("Preview Sample").clicked() {
                            if let Some(g) = pick_sample_game(model) {
                                model.load_ansi_preview(&g, false, false, false);
                            }
                        }
                    });
                });
            }
        }

        if let Some(err) = &model.preview_error {
            ui.label(RichText::new(err).size(11.5).color(theme::ORANGE));
        }
    });
}

fn draw_preview_footer(ui: &mut Ui, model: &mut PackModel) {
    ui.add_space(4.0);
    let mut trigger_ai = false;
    let mut trigger_reset = false;
    ui.horizontal(|ui| {
        let lbl = match model.preview_tab {
            PreviewTab::Readme => format!("README.ANS (Default · {})", model.settings.readme_preview_style.title()),
            PreviewTab::Readme2 => "README2.ANS (Tab / F7 Alternate)".to_string(),
            PreviewTab::BoxArt => "Original eXoDOS Box Art".to_string(),
        };
        ui.label(RichText::new(lbl).size(11.5).color(theme::TEXT_SECONDARY));
        if model.preview_is_ai && model.preview_tab != PreviewTab::BoxArt {
            badge_pill(ui, "AI Artist", theme::PURPLE);
        }
        ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
            if ui
                .add_enabled(!model.preview_ai_enhancing, egui::Button::new("AI Artist"))
                .clicked()
            {
                trigger_ai = true;
            }
            if model.preview_is_ai && ui.add(egui::Button::new("Reset").frame(false)).clicked() {
                trigger_reset = true;
            }
        });
    });
    if trigger_ai {
        if let Some(g) = model.previewed_game.clone().or_else(|| pick_sample_game(model)) {
            model.load_ansi_preview(&g, false, true, false);
        }
    }
    if trigger_reset {
        if let Some(g) = model.previewed_game.clone() {
            model.load_ansi_preview(&g, false, false, true);
        }
    }
}

fn pick_sample_game(model: &PackModel) -> Option<crate::catalog::Game> {
    if let Some(first) = model.selected_games().first() {
        return Some((*first).clone());
    }
    model
        .games
        .iter()
        .find(|g| g.title.contains("Monkey Island, The (1990)"))
        .or_else(|| model.games.iter().find(|g| g.title.starts_with("DOOM (1993)")))
        .or_else(|| model.games.first())
        .cloned()
}

fn draw_readiness_card(ui: &mut Ui, model: &mut PackModel) {
    let all_ok = model.all_preflight_ok();
    let expanded = !all_ok || model.show_setup_details;

    mac_card(ui, |ui| {
        ui.horizontal(|ui| {
            let (icon, col) = if all_ok {
                ("✓", theme::GREEN)
            } else {
                ("!", theme::ORANGE)
            };
            ui.label(RichText::new(icon).size(16.0).strong().color(col));
            ui.vertical(|ui| {
                ui.label(
                    RichText::new(if all_ok {
                        if model.is_direct_zip_mode() {
                            "Ready to export Direct-ZIP SD"
                        } else {
                            "Ready to build"
                        }
                    } else {
                        "One-time setup needed"
                    })
                    .size(14.5)
                    .strong(),
                );
                let sub = if all_ok {
                    if model.is_direct_zip_mode() {
                        format!(
                            "{} folder and exporter are ready (no Boot.img or disk tools required).",
                            if model.is_win3x_mode() { "eXoWin3x" } else { "eXoDOS" }
                        )
                    } else if model.is_win3x_mode() {
                        "eXoWin3x folder, MS-DOS 7.1 W3XSTART base, and disk tools are ready.".to_string()
                    } else {
                        format!(
                            "eXoDOS folder, {}, and disk tools are ready.",
                            model.settings.dos_base.short_label()
                        )
                    }
                } else if model.is_direct_zip_mode() {
                    "Finish the highlighted items below before exporting.".to_string()
                } else {
                    "Finish the highlighted items below before building your pack.".to_string()
                };
                ui.label(RichText::new(sub).size(11.5).color(theme::TEXT_SECONDARY));
            });
            ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                if all_ok {
                    let lbl = if model.show_setup_details { "Hide" } else { "Configure…" };
                    if ui.add(egui::Button::new(lbl).frame(false)).clicked() {
                        model.show_setup_details = !model.show_setup_details;
                    }
                }
                if ui.button("Setup Wizard…").clicked() {
                    model.show_wizard = true;
                    model.wizard_step = if model.needs_tool_setup() { 0 } else { 1 };
                }
            });
        });

        if expanded {
            ui.separator();
            let items = model.preflight.clone();
            for item in items {
                if !item.ok || model.show_setup_details || item.id != "converter" {
                    ui.horizontal(|ui| {
                        let (ic, col) = if item.ok {
                            ("✓", theme::GREEN)
                        } else {
                            ("!", theme::ORANGE)
                        };
                        ui.label(RichText::new(ic).size(13.0).strong().color(col));
                        ui.vertical(|ui| {
                            ui.label(RichText::new(item.title).size(12.5).strong());
                            ui.label(RichText::new(&item.detail).size(11.5).color(theme::TEXT_SECONDARY));
                            if let Some(tech) = &item.technical_detail {
                                ui.label(RichText::new(tech).size(10.5).color(theme::TEXT_TERTIARY));
                            }
                        });
                        ui.with_layout(egui::Layout::right_to_left(egui::Align::Center), |ui| {
                            match item.id {
                                "collection" => {
                                    let lbl = if item.ok { "Change…" } else { "Choose Folder…" };
                                    if ui.button(lbl).clicked() {
                                        if let Some(dir) = rfd::FileDialog::new()
                                            .set_title("Choose eXoDOS Folder (containing eXo/eXoDOS)")
                                            .pick_folder()
                                        {
                                            model.settings.collection =
                                                HostTools::normalize_collection_root(&dir.to_string_lossy());
                                            model.save_settings();
                                            model.refresh_environment();
                                        }
                                    }
                                }
                                "win3xCollection" => {
                                    let lbl = if item.ok { "Change…" } else { "Choose Folder…" };
                                    if ui.button(lbl).clicked() {
                                        if let Some(dir) = rfd::FileDialog::new()
                                            .set_title("Choose eXoWin3x Folder (containing eXo/eXoWin3x)")
                                            .pick_folder()
                                        {
                                            model.settings.win3x_collection =
                                                HostTools::normalize_win3x_collection_root(&dir.to_string_lossy());
                                            model.save_settings();
                                            model.refresh_environment();
                                        }
                                    }
                                }
                                "dos" => {
                                    if model.is_win3x_mode() || model.settings.dos_base != DosBase::FreeDos || !item.ok {
                                        let lbl = if item.ok {
                                            "Change…"
                                        } else if !model.is_win3x_mode() && model.settings.dos_base == DosBase::MsDos622 {
                                            "Choose Disks…"
                                        } else {
                                            "Choose Boot Disk…"
                                        };
                                        if ui.button(lbl).clicked() {
                                            pick_dos_boot_media(model);
                                        }
                                    }
                                }
                                "converter" => {
                                    if !item.ok && ui.button("Open Settings…").clicked() {
                                        model.show_settings = true;
                                    }
                                }
                                _ => {}
                            }
                        });
                    });
                }
            }
        }
    });
}

pub fn pick_dos_boot_media(model: &mut PackModel) {
    if model.is_win3x_mode() {
        if let Some(file) = rfd::FileDialog::new()
            .set_title("Select Windows 95 OSR2 Boot.img or exowin3x_base.zip")
            .add_filter("DOS Boot Media / Base ZIP", &["img", "ima", "zip", "IMG", "IMA", "ZIP"])
            .pick_file()
        {
            let is_zip = file
                .extension()
                .and_then(|s| s.to_str())
                .map(|s| s.eq_ignore_ascii_case("zip"))
                .unwrap_or(false);
            if is_zip {
                model.settings.dosassets = file.to_string_lossy().to_string();
                model.save_settings();
                model.refresh_environment();
            } else {
                match HostTools::stage_boot_disk_image(&file) {
                    Ok(root) => {
                        model.settings.dosassets = root;
                        model.save_settings();
                        model.refresh_environment();
                    }
                    Err(e) => {
                        model.transient_error = Some(format!("Could not stage boot disk: {e}"));
                    }
                }
            }
        }
        return;
    }
    match model.settings.dos_base {
        DosBase::MsDos71 => {
            if let Some(file) = rfd::FileDialog::new()
                .set_title("Select Windows 95 OSR2 Boot.img")
                .add_filter("DOS Disk Image", &["img", "ima", "IMG", "IMA"])
                .pick_file()
            {
                match HostTools::stage_boot_disk_image(&file) {
                    Ok(root) => {
                        model.settings.dosassets = root;
                        model.save_settings();
                        model.refresh_environment();
                    }
                    Err(e) => {
                        model.transient_error = Some(format!("Could not stage boot disk: {e}"));
                    }
                }
            }
        }
        DosBase::MsDos622 => {
            if let Some(files) = rfd::FileDialog::new()
                .set_title("Select MS-DOS 6.22 Disk1–Disk3 images")
                .add_filter("DOS Disk Image", &["img", "ima", "IMG", "IMA"])
                .pick_files()
            {
                match HostTools::stage_msdos622_disks(&files) {
                    Ok(root) => {
                        model.settings.dosassets = root;
                        model.save_settings();
                        model.refresh_environment();
                    }
                    Err(e) => {
                        model.transient_error = Some(format!("Could not stage MS-DOS 6.22 disks: {e}"));
                    }
                }
            }
        }
        DosBase::FreeDos => {
            if let Some(dir) = rfd::FileDialog::new()
                .set_title("Choose dosassets folder containing freedos/KERNEL.SYS")
                .pick_folder()
            {
                model.settings.dosassets = dir.to_string_lossy().to_string();
                model.save_settings();
                model.refresh_environment();
            }
        }
    }
}

fn draw_build_action_section(ui: &mut Ui, model: &mut PackModel) {
    ui.horizontal(|ui| {
        let title = if model.running {
            if model.is_direct_zip_mode() {
                "Exporting Direct-ZIP SD…".to_string()
            } else {
                "Building Pack…".to_string()
            }
        } else if model.selection.is_empty() {
            if model.is_direct_zip_mode() {
                "Export Direct-ZIP SD".to_string()
            } else {
                "Build Pack".to_string()
            }
        } else if model.selection.len() == 1 {
            if model.is_direct_zip_mode() {
                "Export Direct-ZIP SD (1 Game)".to_string()
            } else {
                "Build Pack (1 Game)".to_string()
            }
        } else if model.is_direct_zip_mode() {
            format!("Export Direct-ZIP SD ({} Games)", model.selection.len())
        } else {
            format!("Build Pack ({} Games)", model.selection.len())
        };

        if prominent_button(ui, &title, model.can_build()).clicked() {
            model.start_build();
        }

        if model.running {
            if ui
                .add(
                    egui::Button::new(RichText::new("Cancel").color(theme::RED))
                        .min_size(Vec2::new(72.0, 32.0)),
                )
                .clicked()
            {
                model.cancel_build();
            }
            ui.spinner();
            if let BuildOutcome::Running(phase) = &model.build_outcome {
                ui.label(RichText::new(phase).size(12.5).color(theme::TEXT_SECONDARY));
            }
        } else if model.selection.is_empty() && !model.all_preflight_ok() {
            ui.label(
                RichText::new("Pick games on the left and finish setup above to build.")
                    .size(12.5)
                    .color(theme::TEXT_SECONDARY),
            );
        } else if model.selection.is_empty() {
            ui.label(
                RichText::new("Select at least one game on the left to build.")
                    .size(12.5)
                    .color(theme::TEXT_SECONDARY),
            );
        } else if !model.all_preflight_ok() {
            ui.label(
                RichText::new("Complete the setup step above to enable building.")
                    .size(12.5)
                    .color(theme::TEXT_SECONDARY),
            );
        }
    });
}

fn draw_build_result_banner(ui: &mut Ui, model: &mut PackModel) {
    let outcome = model.build_outcome.clone();
    match outcome {
        BuildOutcome::Idle | BuildOutcome::Running(_) => {}
        BuildOutcome::Succeeded { pack_dir, vhd_path } => {
            let reveal_target = vhd_path.unwrap_or_else(|| pack_dir.clone());
            let is_dz = model.is_direct_zip_mode();
            let is_direct_sd = is_dz && HostTools::is_mister_sd_root(&pack_dir);
            let title = if is_dz {
                if is_direct_sd {
                    "MiSTer Direct-ZIP SD card ready!".to_string()
                } else {
                    "MiSTer Direct-ZIP SD overlay ready!".to_string()
                }
            } else if model.is_win3x_mode() {
                "Pack ready for MiSTer eXoWin3x / z486!".to_string()
            } else {
                format!("Pack ready for {}!", model.settings.target_core.short_label())
            };
            let msg = if is_dz {
                let core = if model.is_win3x_mode() { "eXoWin3x" } else { "eXoDOS" };
                if is_direct_sd {
                    format!(
                        "Eject SD, run Scripts -> downloader once on MiSTer to install cores & MiSTer_exo, then launch {core} -> F12 -> IDE 0-0 and pick any .zip! ({})",
                        HostTools::display_path(&pack_dir)
                    )
                } else {
                    format!(
                        "Copy the exported games/ folder onto your MiSTer SD root (or click Copy to SD), apply the included downloader.ini & MiSTer.ini snippets, then run Scripts -> downloader once on MiSTer. ({})",
                        HostTools::display_path(&pack_dir)
                    )
                }
            } else if model.is_win3x_mode() {
                format!(
                    "Copy the .vhd file and any cd/ or floppy/ folder to /media/fat/games/Z486/ on your MiSTer SD card. ({})",
                    HostTools::display_path(&pack_dir)
                )
            } else {
                format!(
                    "{} ({})",
                    model.settings.target_core.install_hint(),
                    HostTools::display_path(&pack_dir)
                )
            };
            let mut pick_copy = false;
            inline_banner(ui, theme::GREEN, "✓", &title, &msg, |ui| {
                let reveal_lbl = if cfg!(target_os = "windows") {
                    "Reveal in Explorer"
                } else {
                    "Reveal in Finder"
                };
                if prominent_button(ui, reveal_lbl, true).clicked() {
                    HostTools::reveal_in_file_manager(&reveal_target);
                }
                if !is_direct_sd {
                    let copy_lbl = if model.is_copying {
                        "Copying…"
                    } else {
                        "Copy to SD / Device…"
                    };
                    if ui.add_enabled(!model.is_copying, egui::Button::new(copy_lbl)).clicked() {
                        pick_copy = true;
                    }
                }
            });
            if pick_copy {
                if let Some(dest) = rfd::FileDialog::new()
                    .set_title("Select target SD card, USB drive, or network share")
                    .pick_folder()
                {
                    model.copy_pack_to_destination(pack_dir.clone(), dest.to_string_lossy().to_string());
                }
            }
            let quick_dests = if is_dz {
                model.detected_mister_sd_roots.clone()
            } else {
                model.detected_destinations.clone()
            };
            if !is_direct_sd && !quick_dests.is_empty() {
                ui.horizontal_wrapped(|ui| {
                    ui.label(
                        RichText::new("Detected target SD / share:")
                            .size(11.5)
                            .color(theme::TEXT_SECONDARY),
                    );
                    for d in quick_dests {
                        if ui
                            .add_enabled(
                                !model.is_copying,
                                egui::Button::new(format!("Copy to {}", HostTools::display_path(&d))),
                            )
                            .clicked()
                        {
                            model.copy_pack_to_destination(pack_dir.clone(), d);
                        }
                    }
                });
            }
            if let Some(st) = &model.copy_status {
                let col = if st.starts_with("Copy failed") {
                    theme::ORANGE
                } else {
                    theme::GREEN
                };
                ui.label(RichText::new(st).size(11.5).color(col));
            }
        }
        BuildOutcome::Failed(summary) => {
            let mut open_log = false;
            let mut copy_log = false;
            inline_banner(ui, theme::RED, "X", "Build did not finish", &summary, |ui| {
                if ui.button("Copy Log").clicked() {
                    copy_log = true;
                }
                if !model.log_expanded && ui.button("Show Log").clicked() {
                    open_log = true;
                }
            });
            if open_log {
                model.log_expanded = true;
            }
            if copy_log {
                ui.ctx().copy_text(model.log.clone());
            }
        }
        BuildOutcome::Cancelled => {
            inline_banner(
                ui,
                theme::ORANGE,
                "■",
                "Build cancelled",
                "You can start a new build whenever you're ready.",
                |_| {},
            );
        }
    }
}
