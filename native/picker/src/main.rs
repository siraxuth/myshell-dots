use gtk::{
    gdk, gio, glib,
    prelude::*,
    Orientation::{Horizontal, Vertical},
};
use std::{
    cell::{Cell, RefCell},
    fs,
    io::Write,
    path::PathBuf,
    process::{Command, Stdio},
    rc::Rc,
    time::{Duration, Instant},
};
const GROUPS: &[&str] = &[
    "All emoji",
    "Recent",
    "Favorites",
    "Smileys & Emotion",
    "People & Body",
    "Animals & Nature",
    "Food & Drink",
    "Travel & Places",
    "Activities",
    "Objects",
    "Symbols",
    "Flags",
];
const TONES: &[&str] = &["Default", "🏻", "🏼", "🏽", "🏾", "🏿", "All tones"];
const CLIPS: &[&str] = &["All items", "Text", "Links", "Images", "Colors"];
fn state() -> PathBuf {
    PathBuf::from(std::env::var_os("HOME").unwrap()).join(".local/state/vela/picker")
}
fn read(key: &str) -> String {
    fs::read_to_string(state().join(key)).unwrap_or_default()
}
fn save(key: &str, value: &str) {
    let _ = fs::create_dir_all(state());
    let _ = fs::write(state().join(key), value);
}
fn record(key: &str, s: &str, toggle: bool) {
    let old = read(key);
    let mut list: Vec<_> = old.lines().filter(|x| *x != s).collect();
    if !toggle || !old.lines().any(|x| x == s) {
        list.insert(0, s);
    }
    if !toggle {
        list.truncate(64);
    }
    save(key, &list.join("\n"));
}
fn pipe(cmd: &str, args: &[&str], data: &[u8]) -> Option<Vec<u8>> {
    let mut child = Command::new(cmd)
        .args(args)
        .stdin(Stdio::piped())
        .stdout(if cmd == "wl-copy" {
            Stdio::null()
        } else {
            Stdio::piped()
        })
        .spawn()
        .ok()?;
    child.stdin.take()?.write_all(data).ok()?;
    let out = child.wait_with_output().ok()?;
    out.status.success().then_some(out.stdout)
}
fn active() -> String {
    let Some(out) = Command::new("hyprctl")
        .args(["-j", "activewindow"])
        .output()
        .ok()
    else {
        return String::new();
    };
    let j: serde_json::Value = serde_json::from_slice(&out.stdout).unwrap_or_default();
    let a = j["address"].as_str().unwrap_or("");
    if a.starts_with("0x")
        && a[2..].chars().all(|c| c.is_ascii_hexdigit())
        && j["class"] != "io.vela.Picker"
    {
        a.into()
    } else {
        String::new()
    }
}
fn kind(s: &str) -> usize {
    if s.starts_with("[[ binary") {
        3
    } else if s.starts_with("https://") || s.starts_with("http://") {
        2
    } else if s.starts_with('#')
        && matches!(s.len(), 4 | 5 | 7 | 9)
        && s[1..].chars().all(|c| c.is_ascii_hexdigit())
    {
        4
    } else {
        1
    }
}
fn tone_ok(s: &str, t: usize) -> bool {
    match t {
        0 => !s.chars().any(|c| ('🏻'..='🏿').contains(&c)),
        6 => true,
        _ => s.contains(TONES[t]),
    }
}
#[derive(Clone)]
struct Item {
    key: String,
    label: String,
    group: usize,
    search: String,
}
struct Picker {
    win: gtk::ApplicationWindow,
    title: gtk::Label,
    query: gtk::Entry,
    group: gtk::DropDown,
    tone: gtk::DropDown,
    keep: gtk::CheckButton,
    paste: gtk::CheckButton,
    hint: gtk::Label,
    count: gtk::Label,
    grid: gtk::Grid,
    emoji: Vec<Item>,
    clips: RefCell<Vec<Item>>,
    matches: RefCell<Vec<usize>>,
    clip: Cell<bool>,
    pos: Cell<usize>,
    gen: Cell<u64>,
    target: RefCell<String>,
    loading: Cell<bool>,
}
fn button(s: &str) -> gtk::Button {
    gtk::Button::with_label(s)
}
fn label(s: &str, class: &str) -> gtk::Label {
    let l = gtk::Label::new(Some(s));
    l.add_css_class(class);
    l
}
macro_rules! weak {($p:ident,$($body:tt)*)=>{{let w=Rc::downgrade(&$p);move |_|{if let Some($p)=w.upgrade(){$($body)*}}}}}
impl Picker {
    fn new(app: &gtk::Application) -> Rc<Self> {
        let css = gtk::CssProvider::new();
        css.load_from_data(include_str!("style.css"));
        gtk::style_context_add_provider_for_display(&gdk::Display::default().unwrap(), &css, 800);
        let win = gtk::ApplicationWindow::builder()
            .application(app)
            .title("Vela Picker")
            .decorated(false)
            .resizable(false)
            .hide_on_close(true)
            .build();
        let panel = gtk::Box::new(Vertical, 12);
        panel.add_css_class("panel");
        win.set_child(Some(&panel));
        let head = gtk::Box::new(Horizontal, 10);
        let handle = gtk::WindowHandle::new();
        handle.set_child(Some(&head));
        panel.append(&handle);
        let title = label("Emoji", "title");
        title.set_hexpand(true);
        title.set_xalign(0.);
        head.append(&title);
        let keep = gtk::CheckButton::with_label("Keep open");
        keep.set_active(read("keep") == "1");
        head.append(&keep);
        let close = button("×");
        head.append(&close);
        let query = gtk::Entry::builder()
            .placeholder_text("Search  ·  ค้นหา")
            .build();
        panel.append(&query);
        let filters = gtk::Box::new(Horizontal, 8);
        panel.append(&filters);
        let group = gtk::DropDown::from_strings(GROUPS);
        group.set_hexpand(true);
        filters.append(&group);
        let tone = gtk::DropDown::from_strings(TONES);
        tone.set_selected(read("tone").parse::<u32>().unwrap_or(0).min(6));
        filters.append(&tone);
        let paste = gtk::CheckButton::with_label("Auto paste");
        paste.set_active(read("paste") != "0");
        filters.append(&paste);
        let grid = gtk::Grid::builder()
            .column_spacing(6)
            .row_spacing(6)
            .column_homogeneous(true)
            .row_homogeneous(true)
            .width_request(458)
            .height_request(330)
            .build();
        panel.append(&grid);
        let foot = gtk::Box::new(Horizontal, 7);
        panel.append(&foot);
        let hint = label("", "muted");
        hint.set_hexpand(true);
        hint.set_xalign(0.);
        hint.set_ellipsize(gtk::pango::EllipsizeMode::End);
        hint.set_max_width_chars(30);
        foot.append(&hint);
        let prev = button("‹");
        let next = button("›");
        let count = label("", "accent");
        foot.append(&prev);
        foot.append(&count);
        foot.append(&next);
        let emoji = include_str!("../emoji.tsv")
            .lines()
            .map(|line| {
                let mut parts = line.split('\t');
                let key = parts.next().unwrap().into();
                let g = parts.next().unwrap();
                let group = GROUPS.iter().position(|&v| v == g).unwrap();
                Item {
                    key,
                    label: parts.next().unwrap().into(),
                    group,
                    search: line.to_lowercase(),
                }
            })
            .collect();
        let p = Rc::new(Self {
            win,
            title,
            query,
            group,
            tone,
            keep,
            paste,
            hint,
            count,
            grid,
            emoji,
            clips: Default::default(),
            matches: Default::default(),
            clip: Cell::new(false),
            pos: Cell::new(0),
            gen: Cell::new(0),
            target: Default::default(),
            loading: Cell::new(false),
        });
        close.connect_clicked(weak!(p,p.hide();));
        p.query.connect_changed(weak!(p,p.filter();));
        p.group.connect_selected_notify(weak!(p,p.filter();));
        p.tone.connect_selected_notify(
            weak!(p,save("tone",&p.tone.selected().to_string());p.filter();),
        );
        p.keep.connect_toggled(weak!(p,save("keep",if p.keep.is_active(){"1"}else{"0"});p.paste.set_sensitive(!p.keep.is_active());));
        p.paste
            .connect_toggled(weak!(p,save("paste",if p.paste.is_active(){"1"}else{"0"});));
        prev.connect_clicked(weak!(p,p.step(-1,true);));
        next.connect_clicked(weak!(p,p.step(1,true);));
        let scroll = gtk::EventControllerScroll::new(
            gtk::EventControllerScrollFlags::VERTICAL | gtk::EventControllerScrollFlags::DISCRETE,
        );
        let w = Rc::downgrade(&p);
        scroll.connect_scroll(move |_, _, dy| {
            if let Some(p) = w.upgrade() {
                p.step(dy.signum() as isize, true)
            }
            glib::Propagation::Stop
        });
        p.grid.add_controller(scroll);
        let keys = gtk::EventControllerKey::new();
        let w = Rc::downgrade(&p);
        keys.connect_key_pressed(move |_, k, _, mods| {
            let Some(p) = w.upgrade() else {
                return glib::Propagation::Proceed;
            };
            let cols = if p.clip.get() { 1 } else { 8 };
            match k {
                gdk::Key::Escape => p.hide(),
                gdk::Key::Page_Down => p.step(1, true),
                gdk::Key::Page_Up => p.step(-1, true),
                gdk::Key::Up => p.step(-cols, false),
                gdk::Key::Down => p.step(cols, false),
                gdk::Key::Left if p.query.text().is_empty() => p.step(-1, false),
                gdk::Key::Right if p.query.text().is_empty() => p.step(1, false),
                gdk::Key::Return | gdk::Key::KP_Enter => {
                    p.choose(p.pos.get(), mods.contains(gdk::ModifierType::SHIFT_MASK))
                }
                _ => return glib::Propagation::Proceed,
            }
            glib::Propagation::Stop
        });
        keys.set_propagation_phase(gtk::PropagationPhase::Capture);
        p.query.add_controller(keys);
        let escape = gtk::EventControllerKey::new();
        let weak = Rc::downgrade(&p);
        escape.connect_key_pressed(move |_, key, _, _| {
            if key == gdk::Key::Escape {
                if let Some(p) = weak.upgrade() {
                    p.hide();
                }
                return glib::Propagation::Stop;
            }
            glib::Propagation::Proceed
        });
        p.win.add_controller(escape);
        let w = Rc::downgrade(&p);
        p.win.connect_close_request(move |_| {
            if let Some(p) = w.upgrade() {
                p.hide()
            }
            glib::Propagation::Stop
        });
        p
    }
    fn hide(&self) {
        self.win.set_visible(false);
        self.gen.set(self.gen.get() + 1);
        self.clips.borrow_mut().clear();
        self.matches.borrow_mut().clear();
        while let Some(c) = self.grid.first_child() {
            self.grid.remove(&c)
        }
    }
    fn open(self: &Rc<Self>, clip: bool) {
        if self.win.is_visible() && self.clip.get() == clip {
            self.hide();
            return;
        }
        if !self.win.is_visible() {
            *self.target.borrow_mut() = active()
        }
        self.gen.set(self.gen.get() + 1);
        let gen = self.gen.get();
        self.clip.set(clip);
        self.loading.set(clip);
        self.clips.borrow_mut().clear();
        self.title
            .set_text(if clip { "Clipboard" } else { "Emoji" });
        self.tone.set_visible(!clip);
        self.paste.set_visible(!clip);
        self.paste.set_sensitive(!self.keep.is_active());
        self.group.set_model(Some(&gtk::StringList::new(if clip {
            CLIPS
        } else {
            GROUPS
        })));
        self.group.set_selected(0);
        self.query.set_text("");
        self.filter();
        self.win.present();
        // On remap Wayland may leave focus with the previous client.
        let weak = Rc::downgrade(self);
        glib::timeout_add_local_once(Duration::from_millis(75), move || {
            let Some(p) = weak.upgrade() else { return };
            if p.gen.get() != gen || !p.win.is_visible() || p.win.is_active() {
                return;
            }
            let target = p.target.borrow().clone();
            if !target.is_empty() && active() == target {
                let _ = Command::new("hyprctl")
                    .args([
                        "dispatch",
                        "hl.dsp.focus({window='class:^io[.]vela[.]Picker$'})",
                    ])
                    .output();
                p.query.grab_focus();
            }
        });
        self.query.grab_focus();
        if clip {
            let task = gio::spawn_blocking(|| {
                let o = Command::new("cliphist")
                    .arg("list")
                    .output()
                    .ok()
                    .filter(|o| o.status.success())?;
                Some(
                    String::from_utf8_lossy(&o.stdout)
                        .lines()
                        .filter_map(|l| {
                            let (id, s) = l.split_once('\t')?;
                            if !id.bytes().all(|b| b.is_ascii_digit()) {
                                return None;
                            }
                            Some(Item {
                                key: id.into(),
                                label: s.into(),
                                group: kind(s),
                                search: s.to_lowercase(),
                            })
                        })
                        .collect::<Vec<_>>(),
                )
            });
            let p = self.clone();
            glib::spawn_future_local(async move {
                let result = task.await.ok().flatten();
                if p.gen.get() != gen {
                    return;
                }
                p.loading.set(false);
                let failed = result.is_none();
                *p.clips.borrow_mut() = result.unwrap_or_default();
                p.filter();
                if failed {
                    p.hint.set_text("Cannot read cliphist")
                }
            });
        }
    }
    fn size(&self) -> usize {
        if self.clip.get() {
            6
        } else {
            48
        }
    }
    fn filter(self: &Rc<Self>) {
        let g = self.group.selected() as usize;
        let t = self.tone.selected() as usize;
        let q = self.query.text().to_lowercase();
        let clip = self.clip.get();
        let clips = self.clips.borrow();
        let items = if clip { &*clips } else { &self.emoji };
        let saved = if !clip && (g == 1 || g == 2) {
            read(if g == 1 { "recent" } else { "stars" })
        } else {
            String::new()
        };
        let mut m: Vec<_> = items
            .iter()
            .enumerate()
            .filter(|(_, x)| {
                let ok = if clip {
                    g == 0 || g == x.group
                } else if g == 1 || g == 2 {
                    saved.lines().any(|s| s == x.key)
                } else {
                    (g == 0 || g == x.group) && tone_ok(&x.key, t)
                };
                ok && q.split_whitespace().all(|s| x.search.contains(s))
            })
            .map(|(i, _)| i)
            .collect();
        if !saved.is_empty() {
            m.sort_by_key(|&i| saved.lines().position(|s| s == items[i].key))
        }
        self.matches.replace(m);
        self.pos.set(0);
        self.render()
    }
    fn step(self: &Rc<Self>, d: isize, page: bool) {
        let n = self.matches.borrow().len();
        if n == 0 {
            return;
        }
        let size = self.size();
        let pos = self.pos.get();
        let new = if page {
            ((pos / size).saturating_add_signed(d)).min((n - 1) / size) * size
        } else {
            pos.saturating_add_signed(d).min(n - 1)
        };
        if new == pos {
            return;
        }
        self.pos.set(new);
        self.render();
    }
    fn render(self: &Rc<Self>) {
        while let Some(c) = self.grid.first_child() {
            self.grid.remove(&c)
        }
        let clip = self.clip.get();
        let clips = self.clips.borrow();
        let items = if clip { &*clips } else { &self.emoji };
        let m = self.matches.borrow();
        let size = self.size();
        let page = self.pos.get() / size;
        self.count.set_text(&format!(
            "{} / {}",
            if m.is_empty() { 0 } else { page + 1 },
            m.len().div_ceil(size)
        ));
        self.hint.set_text(if clip {
            "Enter to copy  ·  Esc to close"
        } else if self.keep.is_active() {
            "Copy  ·  Right-click to favorite"
        } else {
            "Right-click to favorite"
        });
        if m.is_empty() {
            self.grid.attach(
                &label(
                    if self.loading.get() {
                        "Loading…"
                    } else {
                        "No matches"
                    },
                    "muted",
                ),
                0,
                0,
                1,
                1,
            );
            return;
        }
        let cols = if clip { 1 } else { 8 };
        for slot in (m.len() - page * size).min(size)..size {
            self.grid.attach(
                &gtk::Box::new(Horizontal, 0),
                (slot % cols) as i32,
                (slot / cols) as i32,
                1,
                1,
            );
        }
        let stars = read("stars");
        for (slot, &i) in m.iter().skip(page * size).take(size).enumerate() {
            let item = &items[i];
            let index = page * size + slot;
            let b = gtk::Button::new();
            if clip {
                let row = gtk::Box::new(Horizontal, 10);
                let tag = label(CLIPS[item.group], "accent");
                row.append(&tag);
                let l = label(&item.label, "body");
                l.set_ellipsize(gtk::pango::EllipsizeMode::End);
                l.set_max_width_chars(35);
                l.set_xalign(0.);
                row.append(&l);
                b.set_child(Some(&row));
                b.add_css_class("clip");
                if item.group == 3 {
                    let pic = gtk::Picture::new();
                    pic.set_size_request(48, 32);
                    row.prepend(&pic);
                    let id = item.key.clone();
                    let weak = pic.downgrade();
                    glib::spawn_future_local(async move {
                        glib::timeout_future(Duration::from_millis(90)).await;
                        if weak.upgrade().is_none() {
                            return;
                        }
                        let task = gio::spawn_blocking(move || {
                            let data = pipe("cliphist", &["decode"], id.as_bytes())?;
                            let stream =
                                gio::MemoryInputStream::from_bytes(&glib::Bytes::from_owned(data));
                            let pix = gtk::gdk_pixbuf::Pixbuf::from_stream_at_scale(
                                &stream,
                                48,
                                32,
                                true,
                                gio::Cancellable::NONE,
                            )
                            .ok()?;
                            Some(gdk::Texture::for_pixbuf(&pix))
                        });
                        if let (Ok(Some(tex)), Some(pic)) = (task.await, weak.upgrade()) {
                            pic.set_paintable(Some(&tex))
                        }
                    });
                }
            } else {
                b.set_label(&item.key);
                b.set_tooltip_text(Some(&item.label));
                b.add_css_class("tile");
                if stars.lines().any(|s| s == item.key) {
                    b.add_css_class("star")
                }
                let right = gtk::GestureClick::new();
                right.set_button(3);
                let key = item.key.clone();
                let w = Rc::downgrade(self);
                right.connect_pressed(move |_, _, _, _| {
                    record("stars", &key, true);
                    if let Some(p) = w.upgrade() {
                        if p.group.selected() == 2 {
                            p.filter()
                        } else {
                            p.render()
                        }
                    }
                });
                b.add_controller(right);
            }
            if index == self.pos.get() {
                b.add_css_class("selected")
            }
            let w = Rc::downgrade(self);
            b.connect_clicked(move |_| {
                if let Some(p) = w.upgrade() {
                    p.choose(index, false)
                }
            });
            let cols = if clip { 1 } else { 8 };
            self.grid
                .attach(&b, slot as i32 % cols, slot as i32 / cols, 1, 1)
        }
    }
    fn choose(self: &Rc<Self>, index: usize, copy_only: bool) {
        let Some(&i) = self.matches.borrow().get(index) else {
            return;
        };
        let clip = self.clip.get();
        let key = if clip {
            self.clips.borrow()[i].key.clone()
        } else {
            self.emoji[i].key.clone()
        };
        let keep = self.keep.is_active();
        let paste = !clip && !keep && !copy_only && self.paste.is_active();
        let target = self.target.borrow().clone();
        if !clip {
            record("recent", &key, false)
        }
        if !keep {
            self.hide()
        } else {
            self.hint.set_text("Copying…");
            self.query.grab_focus();
        }
        let gen = self.gen.get();
        let task = gio::spawn_blocking(move || {
            let data = if clip {
                pipe("cliphist", &["decode"], key.as_bytes())?
            } else {
                key.into_bytes()
            };
            if data.is_empty() {
                return None;
            }
            pipe("wl-copy", &[], &data)?;
            if paste && !target.is_empty() {
                std::thread::sleep(Duration::from_millis(45));
                if active() == target {
                    let _=Command::new("hyprctl").args(["dispatch",&format!("hl.dsp.send_shortcut({{mods='CTRL',key='V',window='address:{target}'}})")]).output();
                }
            }
            Some(())
        });
        let p = self.clone();
        glib::spawn_future_local(async move {
            let ok = task.await.ok().flatten().is_some();
            if p.gen.get() != gen {
                return;
            }
            if keep {
                p.hint.set_text(if ok { "Copied ✓" } else { "Copy failed" })
            } else if !ok {
                let _ = Command::new("notify-send")
                    .args(["Vela", "Copy failed"])
                    .status();
            }
        });
    }
}
fn main() {
    // A small 2D panel needs no Vulkan pipeline or resident GPU context.
    if std::env::var_os("GSK_RENDERER").is_none() {
        std::env::set_var("GSK_RENDERER", "cairo");
    }
    let app = gtk::Application::builder()
        .application_id("io.vela.Picker")
        .flags(gio::ApplicationFlags::HANDLES_COMMAND_LINE)
        .build();
    let picker = std::cell::OnceCell::new();
    app.connect_command_line(move |app, cmd| {
        let start = Instant::now();
        let args = cmd.arguments();
        let mode = args.get(1).and_then(|v| v.to_str()).unwrap_or("emoji");
        if mode == "quit" {
            app.quit();
            return glib::ExitCode::SUCCESS;
        }
        let p = picker.get_or_init(|| {
            let p = Picker::new(app);
            gtk::prelude::WidgetExt::realize(&p.win);
            if mode == "background" {
                // Shape the first page before the shortcut without mapping a window.
                let layout = p.win.create_pango_layout(None);
                layout.set_font_description(Some(&gtk::pango::FontDescription::from_string(
                    "Noto Color Emoji 19",
                )));
                layout.set_text(
                    &p.emoji
                        .iter()
                        .take(48)
                        .map(|x| x.key.as_str())
                        .collect::<String>(),
                );
                let _ = layout.pixel_size();
            }
            p
        });
        if mode != "background" {
            p.open(mode == "clipboard");
            if std::env::var_os("VELA_TIMING").is_some() {
                eprintln!("{mode} ready {:?}", start.elapsed());
            }
        }
        glib::ExitCode::SUCCESS
    });
    app.run();
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn categories_and_search() {
        let data = include_str!("../emoji.tsv");
        assert_eq!(data.lines().count(), 3944);
        assert!(data
            .lines()
            .all(|l| GROUPS.contains(&l.split('\t').nth(1).unwrap())));
        assert!(data
            .lines()
            .any(|l| l.starts_with("😀") && l.contains("ยิ้ม") && l.contains("grin")));
    }
    #[test]
    fn tones() {
        assert!(tone_ok("👋", 0));
        assert!(!tone_ok("👋🏽", 0));
        assert!(tone_ok("👋🏽", 3));
        assert!(tone_ok("👋🏽", 6));
    }
    #[test]
    fn clips() {
        assert_eq!(kind("[[ binary data 23 KiB png 12x12 ]]"), 3);
        assert_eq!(kind("https://example.com"), 2);
        assert_eq!(kind("#abcdef"), 4);
        assert_eq!(kind("#hello"), 1);
    }
}
