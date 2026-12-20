use anyhow::{bail, ensure, Context, Result};
use serde_json::{json, Value};
use std::{
    env,
    fs::{self, File},
    io::{BufWriter, Write},
    os::unix::{fs::DirBuilderExt, process::CommandExt},
    path::{Path, PathBuf},
    process::{Command, Stdio},
    thread,
};

fn runtime() -> Result<PathBuf> {
    Ok(
        PathBuf::from(env::var_os("XDG_RUNTIME_DIR").context("missing runtime dir")?)
            .canonicalize()?,
    )
}
fn home() -> Result<PathBuf> {
    Ok(PathBuf::from(env::var_os("HOME").context("missing home")?))
}
fn query(name: &str) -> Result<Value> {
    let r = Command::new("hyprctl").args(["-j", name]).output()?;
    ensure!(r.status.success(), "Hyprland query failed: {name}");
    Ok(serde_json::from_slice(&r.stdout)?)
}
fn hide(on: bool) -> Result<()> {
    let r = Command::new("hyprctl")
        .args(["eval", &format!("hl.config({{cursor={{invisible={on}}}}})")])
        .output()?;
    ensure!(
        r.status.success() && r.stdout.starts_with(b"ok"),
        "cursor visibility failed"
    );
    Ok(())
}
struct Hidden(bool);
impl Drop for Hidden {
    fn drop(&mut self) {
        if self.0 {
            let _ = hide(false);
        }
    }
}
fn snap(p: &Path, cursor: bool) -> Result<()> {
    let mut c = Command::new("grim");
    c.args(["-t", "ppm", "-s", "1"]);
    if cursor {
        c.arg("-c");
    }
    ensure!(c.arg(p).status()?.success(), "grim failed");
    Ok(())
}
fn frames(dir: &Path) -> Result<()> {
    let prior = Command::new("hyprctl")
        .args(["-j", "getoption", "cursor:invisible"])
        .output()?;
    let cfg: Value = serde_json::from_slice(&prior.stdout)?;
    let invisible = cfg["bool"]
        .as_bool()
        .or_else(|| cfg["int"].as_i64().map(|v| v != 0))
        .context("unknown cursor state")?;
    snap(&dir.join("cursor.ppm"), true)?;
    let _guard = Hidden(!invisible);
    if !invisible {
        hide(true)?;
    }
    snap(&dir.join("clean.ppm"), false)
}
fn prepare() -> Result<()> {
    let session = tempfile::Builder::new()
        .prefix("capture-dashboard-")
        .tempdir_in(runtime()?)?;
    let dir = session.path();
    let (mons, clients, focus) = thread::scope(|scope| -> Result<_> {
        let m = scope.spawn(|| query("monitors"));
        let w = scope.spawn(|| query("clients"));
        let f = scope.spawn(|| query("activewindow"));
        frames(dir)?;
        Ok((
            m.join().unwrap()?,
            w.join().unwrap()?,
            f.join().unwrap().unwrap_or(Value::Null),
        ))
    })?;
    let mut monitors = Vec::new();
    let (mut x0, mut y0, mut x1, mut y1) = (i64::MAX, i64::MAX, i64::MIN, i64::MIN);
    for m in mons.as_array().context("monitors")? {
        let x = m["x"].as_i64().context("monitor x")?;
        let y = m["y"].as_i64().context("monitor y")?;
        let scale = m["scale"].as_f64().unwrap_or(1.);
        let mut w = m["width"].as_f64().context("width")?;
        let mut h = m["height"].as_f64().context("height")?;
        if m["transform"].as_i64().unwrap_or(0) % 2 != 0 {
            std::mem::swap(&mut w, &mut h);
        }
        let (w, h) = ((w / scale).round() as i64, (h / scale).round() as i64);
        x0 = x0.min(x);
        y0 = y0.min(y);
        x1 = x1.max(x + w);
        y1 = y1.max(y + h);
        monitors.push(
            json!({"name":m["name"],"x":x,"y":y,"width":w,"height":h,"focused":m["focused"]}),
        );
    }
    ensure!(!monitors.is_empty(), "No display");
    let windows:Vec<_>=clients.as_array().context("windows")?.iter().filter(|c|
        c["mapped"]==true && c["class"]!="screenshot-editor" && !c["workspace"]["name"].as_str().unwrap_or("").starts_with("special"))
        .map(|c|json!({"address":c["address"],"title":c["title"],"class":c["class"],"at":c["at"],"size":c["size"]})).collect();
    let focused = monitors
        .iter()
        .find(|m| m["focused"] == true)
        .map(|m| &m["name"]);
    let manifest = json!({"monitors":monitors,"windows":windows,"focusedMonitor":focused,"focusedWindow":focus["address"],"snapshotDir":dir,"snapshotCursor":dir.join("cursor.ppm"),"snapshotClean":dir.join("clean.ppm"),"snapshotRect":[x0,y0,x1-x0,y1-y0]});
    let path = dir.join("manifest.json");
    fs::write(&path, serde_json::to_vec(&manifest)?)?;
    writeln!(std::io::stdout(), "{}", path.display())?;
    let _ = session.keep();
    Ok(())
}
fn session(path: &Path) -> Result<PathBuf> {
    let dir = path.parent().context("no session")?;
    ensure!(
        path.file_name().is_some_and(|n| n == "manifest.json")
            && dir.parent() == Some(runtime()?.as_path())
            && dir
                .file_name()
                .and_then(|n| n.to_str())
                .is_some_and(|n| n.starts_with("capture-dashboard-"))
            && !dir.is_symlink(),
        "invalid session"
    );
    Ok(dir.to_owned())
}
fn cleanup(dir: &Path) -> Result<()> {
    for name in ["manifest.json", "cursor.ppm", "clean.ppm"] {
        let f = dir.join(name);
        if f.exists() {
            fs::remove_file(f)?;
        }
    }
    fs::remove_dir(dir)?;
    Ok(())
}
fn detached(cmd: &mut Command) -> Result<()> {
    cmd.stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .process_group(0)
        .spawn()?;
    Ok(())
}
fn crop(data: &[u8], rect: [i64; 4], mut out: impl Write) -> Result<()> {
    let mut pieces = data.splitn(4, |&b| b == b'\n');
    ensure!(pieces.next() == Some(b"P6".as_slice()), "expected RGB");
    let dims = std::str::from_utf8(pieces.next().context("size")?)?;
    let (w, h) = dims.split_once(' ').context("dimensions")?;
    let (w, h) = (w.parse::<i64>()?, h.parse::<i64>()?);
    ensure!(pieces.next() == Some(b"255".as_slice()), "expected 8 bit");
    let pixels = pieces.next().context("pixels")?;
    ensure!(
        w > 0 && h > 0 && w <= 131072 && h <= 131072 && pixels.len() == (w * h * 3) as usize,
        "invalid frame"
    );
    let [x, y, rw, rh] = rect;
    let (left, top, right, bottom) = (
        x.max(0),
        y.max(0),
        x.saturating_add(rw).min(w),
        y.saturating_add(rh).min(h),
    );
    ensure!(right > left && bottom > top, "empty capture");
    let mut enc = png::Encoder::new(&mut out, (right - left) as u32, (bottom - top) as u32);
    enc.set_color(png::ColorType::Rgb);
    enc.set_depth(png::BitDepth::Eight);
    enc.set_compression(png::Compression::Fast);
    let mut writer = enc.write_header()?;
    let mut buf = Vec::with_capacity(((right - left) * (bottom - top) * 3) as usize);
    for row in top..bottom {
        buf.extend_from_slice(
            &pixels[((row * w + left) * 3) as usize..((row * w + right) * 3) as usize],
        );
    }
    writer.write_image_data(&buf)?;
    writer.finish()?;
    out.flush()?;
    Ok(())
}
fn dispatch(path: &Path, dir: &Path, p: Value) -> Result<()> {
    let m: Value = serde_json::from_slice(&fs::read(path)?)?;
    let target = p["target"].as_str().context("target")?;
    let record = p["mode"] == "record";
    let cursor = p["cursor"] == true;
    let scripts = home()?.join(".config/quickshell/rice-desktop/ported/backend");
    let mut rec = Command::new(home()?.join(".local/bin/shadow-record"));
    if p["sound"] == true {
        rec.arg("-s");
    }
    if target == "region" {
        if record {
            return detached(rec.arg("-r"));
        }
        let mut region = Command::new("bash");
        region.arg(scripts.join("screenshot-smart.sh"));
        if cursor {
            region.arg("--cursor");
        }
        return detached(&mut region);
    }
    let (x, y, w, h) = match target {
        "full" => {
            let mon = m["monitors"]
                .as_array()
                .context("monitors")?
                .iter()
                .find(|v| v["name"] == p["monitor"])
                .context("unknown screen")?;
            if record {
                return detached(
                    rec.arg("--monitor")
                        .arg(mon["name"].as_str().context("name")?),
                );
            }
            (&mon["x"], &mon["y"], &mon["width"], &mon["height"])
        }
        "window" => {
            let win = m["windows"]
                .as_array()
                .context("windows")?
                .iter()
                .find(|v| v["address"] == p["windowAddress"])
                .context("unknown window")?;
            if record {
                let clients = query("clients")?;
                let c = clients
                    .as_array()
                    .context("clients")?
                    .iter()
                    .find(|c| c["address"] == win["address"])
                    .context("closed window")?;
                let [x, y]: [i64; 2] = serde_json::from_value(c["at"].clone())?;
                let [w, h]: [i64; 2] = serde_json::from_value(c["size"].clone())?;
                return detached(rec.arg("-r").arg(format!("{w}x{h}{x:+}{y:+}")));
            }
            (
                &win["at"][0],
                &win["at"][1],
                &win["size"][0],
                &win["size"][1],
            )
        }
        _ => bail!("unknown target"),
    };
    let [ox, oy, _, _]: [i64; 4] = serde_json::from_value(m["snapshotRect"].clone())?;
    let rect = [
        x.as_i64().context("x")? - ox,
        y.as_i64().context("y")? - oy,
        w.as_i64().context("w")?,
        h.as_i64().context("h")?,
    ];
    let data = fs::read(dir.join(if cursor { "cursor.ppm" } else { "clean.ppm" }))?;
    let cache = home()?.join(".cache/rice/screenshots");
    fs::DirBuilder::new()
        .recursive(true)
        .mode(0o700)
        .create(&cache)?;
    let mut tmp = tempfile::Builder::new()
        .prefix("capture-")
        .suffix(".png")
        .tempfile_in(cache)?;
    crop(&data, rect, BufWriter::new(tmp.as_file_mut()))?;
    let (_, shot) = tmp.keep()?;
    let _ = Command::new("wl-copy")
        .args(["--type", "image/png"])
        .stdin(File::open(&shot)?)
        .status();
    detached(
        Command::new("/usr/bin/python3")
            .arg(scripts.join("screenshot-editor/editor.py"))
            .arg(shot),
    )
}
fn main() -> Result<()> {
    let args: Vec<_> = env::args().collect();
    match args.get(1).map(String::as_str) {
        Some("prepare") => prepare(),
        Some(cmd @ ("dispatch" | "cancel")) => {
            let path = Path::new(args.get(2).context("manifest")?);
            let dir = session(path)?;
            let result = if cmd == "dispatch" {
                dispatch(
                    path,
                    &dir,
                    serde_json::from_str(args.get(3).context("request")?)?,
                )
            } else {
                Ok(())
            };
            let cleared = cleanup(&dir);
            result.and(cleared)
        }
        _ => bail!("expected prepare, cancel or dispatch"),
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn crops_clipped_rgb() {
        let mut out = vec![];
        crop(b"P6\n2 2\n255\nabcdefghijkl", [-1, 1, 3, 2], &mut out).unwrap();
        let mut reader = png::Decoder::new(std::io::Cursor::new(out))
            .read_info()
            .unwrap();
        let mut pixels = [0; 6];
        reader.next_frame(&mut pixels).unwrap();
        assert_eq!(&pixels, b"ghijkl");
    }
    #[test]
    fn rejects_bad_frames() {
        assert!(crop(b"P6\n2 2\n255\nabc", [0, 0, 1, 1], Vec::new()).is_err());
    }
    #[test]
    fn rejects_foreign_dir() {
        assert!(session(Path::new("/tmp/not-capture/manifest.json")).is_err());
    }
}
