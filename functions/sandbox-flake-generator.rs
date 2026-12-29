#!/usr/bin/env rust-script
//! ```cargo
//! [dependencies]
//! anyhow = "1"
//! clap = { version = "4", features = ["derive"] }
//! indexmap = { version = "2", features = ["serde"] }
//! serde = { version = "1", features = ["derive"] }
//! toml = { version = "0.8", features = ["preserve_order"] }
//! ```

use std::collections::BTreeMap;
use std::fmt;
use std::fs;
use std::io::{self, Write};
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

use anyhow::{anyhow, bail, Context, Result};
use clap::Parser;
use indexmap::IndexMap;
use serde::de::{self, SeqAccess, Visitor};
use serde::{Deserialize, Deserializer};

const BASE_SET: &str = "base";
const ASSETS_DIR_NAME: &str = "sandbox-flake-generator-assets";

#[derive(Debug, Parser)]
#[command(about = "Generate a sandboxed OpenCode flake for a project")]
struct Cli {
    #[arg(value_name = "SETS")]
    keys: Vec<String>,
    #[arg(short, long, default_value = "flake.nix", value_name = "PATH")]
    output: PathBuf,
    #[arg(short, long)]
    force: bool,
    #[arg(long)]
    stdout: bool,
    #[arg(short, long)]
    yes: bool,
    #[arg(long)]
    list: bool,
    #[arg(long)]
    tree: bool,

    /// Allow running nix commands inside the sandbox (implies --allow-unix-sockets)
    #[arg(long)]
    allow_nix: bool,
    #[arg(long)]
    allow_unix_sockets: bool,

    /// Always work in this directory, wherever launched
    #[arg(long, value_name = "DIR")]
    workspace_dir: Option<String>,

    /// Headless browser engines to support (e.g. chromium,firefox)
    #[arg(long, value_name = "ENGINES", value_delimiter = ',')]
    allow_headless_browsers: Vec<String>,
}

#[derive(Debug, Clone)]
enum AllowedDomain {
    AllMethods,
    Methods(Vec<String>),
}

#[derive(Debug, Clone, Default, Deserialize)]
#[serde(deny_unknown_fields)]
struct SetConfig {
    #[serde(default)]
    description: String,
    #[serde(default)]
    flake_inputs: IndexMap<String, String>,
    #[serde(default)]
    overlays: Vec<String>,
    #[serde(default)]
    definitions: IndexMap<String, String>,
    #[serde(default)]
    allowed_packages: Vec<String>,
    #[serde(default)]
    allowed_packages_linux: Vec<String>,
    #[serde(default)]
    allowed_packages_darwin: Vec<String>,
    #[serde(default)]
    rw_dirs: Vec<String>,
    #[serde(default)]
    rw_files: Vec<String>,
    #[serde(default)]
    ro_dirs: Vec<String>,
    #[serde(default)]
    ro_files: Vec<String>,
    #[serde(default)]
    masked_dirs: Vec<String>,
    #[serde(default)]
    masked_files: Vec<String>,
    #[serde(default)]
    env: IndexMap<String, String>,
    #[serde(default)]
    allowed_domains: IndexMap<String, AllowedDomain>,
    #[serde(default)]
    java_proxy_integration: bool,
}

#[derive(Debug, Clone)]
struct LoadedSet {
    name: String,
    config: SetConfig,
}

struct Assets {
    dir: PathBuf,
    base: LoadedSet,
    sets: IndexMap<String, LoadedSet>,
}

#[derive(Debug, Default)]
struct SandboxOptions {
    allow_nix: bool,
    allow_unix_sockets: bool,
    workspace_dir: Option<String>,
    allow_headless_browsers: Vec<String>,
}

fn env_script_path() -> Option<PathBuf> {
    std::env::var_os("RUST_SCRIPT_PATH")
        .filter(|path| !path.is_empty())
        .map(PathBuf::from)
}

fn script_path() -> PathBuf {
    env_script_path()
        .or_else(|| std::env::current_exe().ok())
        .unwrap_or_else(|| PathBuf::from("."))
}

fn script_name() -> String {
    env_script_path()
        .or_else(|| std::env::args_os().next().map(PathBuf::from))
        .and_then(|path| {
            path.file_name()
                .map(|name| name.to_string_lossy().into_owned())
        })
        .unwrap_or_else(|| "sandbox-flake-generator".to_string())
}

fn assets_dir() -> Result<PathBuf> {
    let script = script_path();
    let dir = script
        .parent()
        .unwrap_or_else(|| Path::new("."))
        .join(ASSETS_DIR_NAME);
    if !dir.is_dir() {
        bail!("assets directory not found: {}", dir.display());
    }
    Ok(dir)
}

fn load_set(path: &Path) -> Result<LoadedSet> {
    let text =
        fs::read_to_string(path).with_context(|| format!("failed to read {}", path.display()))?;
    let config: SetConfig =
        toml::from_str(&text).with_context(|| format!("failed to parse {}", path.display()))?;
    let name = path
        .file_stem()
        .and_then(|stem| stem.to_str())
        .ok_or_else(|| anyhow!("invalid set filename: {}", path.display()))?
        .to_string();
    Ok(LoadedSet { name, config })
}

fn load_assets() -> Result<Assets> {
    let dir = assets_dir()?;
    let mut paths = Vec::new();
    for entry in fs::read_dir(&dir).with_context(|| format!("failed to read {}", dir.display()))? {
        let path = entry?.path();
        if path.extension().and_then(|ext| ext.to_str()) == Some("toml") {
            paths.push(path);
        }
    }
    paths.sort();
    let mut sets = IndexMap::new();
    for path in paths {
        let set = load_set(&path)?;
        sets.insert(set.name.clone(), set);
    }
    let base = sets
        .shift_remove(BASE_SET)
        .ok_or_else(|| anyhow!("missing {BASE_SET}.toml in {}", dir.display()))?;
    Ok(Assets { dir, base, sets })
}

fn nix_str(value: &str) -> String {
    let escaped = value
        .replace('\\', "\\\\")
        .replace('"', "\\\"")
        .replace("${", "\\${");
    format!("\"{escaped}\"")
}

fn indent_expr(expr: &str, indent: usize) -> String {
    let mut lines = expr.trim().lines();
    let Some(first) = lines.next() else {
        return String::new();
    };
    let mut result = first.to_string();
    let pad = " ".repeat(indent);
    for line in lines {
        result.push('\n');
        result.push_str(&pad);
        result.push_str(line);
    }
    result
}

fn render_list(items: &[String], indent: usize, render_item: impl Fn(&str) -> String) -> String {
    if items.is_empty() {
        return "[ ]".to_string();
    }
    let pad = " ".repeat(indent);
    let inner = " ".repeat(indent + 2);
    let mut lines = vec!["[".to_string()];
    for item in items {
        lines.push(format!("{inner}{}", render_item(item)));
    }
    lines.push(format!("{pad}]"));
    lines.join("\n")
}

fn render_attrs(entries: Vec<String>, indent: usize) -> String {
    if entries.is_empty() {
        return "{ }".to_string();
    }
    let pad = " ".repeat(indent);
    let inner = " ".repeat(indent + 2);
    let mut lines = vec!["{".to_string()];
    for entry in entries {
        lines.push(format!("{inner}{entry}"));
    }
    lines.push(format!("{pad}}}"));
    lines.join("\n")
}

fn render_expr_list(items: &[String], indent: usize) -> String {
    render_list(items, indent, |item| indent_expr(item, indent + 2))
}

fn render_str_list(items: &[String], indent: usize) -> String {
    render_list(items, indent, nix_str)
}

fn render_env(env: &IndexMap<String, String>, indent: usize) -> String {
    let entries = env
        .iter()
        .map(|(key, value)| format!("{key} = {};", nix_str(value)))
        .collect();
    render_attrs(entries, indent)
}

fn render_domains(domains: &IndexMap<String, AllowedDomain>, indent: usize) -> String {
    let entries = domains
        .iter()
        .map(|(domain, rule)| {
            let key = nix_str(domain);
            match rule {
                AllowedDomain::AllMethods => format!("{key} = \"*\";"),
                AllowedDomain::Methods(methods) => {
                    let rendered = methods
                        .iter()
                        .map(|method| nix_str(method))
                        .collect::<Vec<_>>()
                        .join(" ");
                    format!("{key} = [ {rendered} ];")
                }
            }
        })
        .collect();
    render_attrs(entries, indent)
}

fn render_packages(config: &SetConfig, indent: usize) -> String {
    let mut parts = Vec::new();
    if !config.allowed_packages.is_empty() {
        parts.push(render_expr_list(&config.allowed_packages, indent));
    }
    if !config.allowed_packages_linux.is_empty() {
        parts.push(format!(
            "pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux {}",
            render_expr_list(&config.allowed_packages_linux, indent)
        ));
    }
    if !config.allowed_packages_darwin.is_empty() {
        parts.push(format!(
            "pkgs.lib.optionals pkgs.stdenv.hostPlatform.isDarwin {}",
            render_expr_list(&config.allowed_packages_darwin, indent)
        ));
    }
    if parts.is_empty() {
        return "[ ]".to_string();
    }
    let pad = " ".repeat(indent);
    parts.join(&format!("\n{pad}++ "))
}

fn render_set_block(set: &LoadedSet, indent: usize) -> String {
    let pad = " ".repeat(indent);
    let inner = " ".repeat(indent + 2);
    let config = &set.config;
    let mut lines = vec![
        format!("{pad}# --- {} ---", set.name),
        format!("{pad}{} = {{", set.name),
    ];
    lines.push(format!(
        "{inner}allowedPackages = {};",
        render_packages(config, indent + 2)
    ));
    for (name, value) in [
        ("rwDirs", render_str_list(&config.rw_dirs, indent + 2)),
        ("rwFiles", render_str_list(&config.rw_files, indent + 2)),
        ("roDirs", render_str_list(&config.ro_dirs, indent + 2)),
        ("roFiles", render_str_list(&config.ro_files, indent + 2)),
        (
            "maskedDirs",
            render_str_list(&config.masked_dirs, indent + 2),
        ),
        (
            "maskedFiles",
            render_str_list(&config.masked_files, indent + 2),
        ),
        ("env", render_env(&config.env, indent + 2)),
        (
            "allowedDomains",
            render_domains(&config.allowed_domains, indent + 2),
        ),
    ] {
        lines.push(format!("{inner}{name} = {value};"));
    }
    lines.push(format!("{pad}}};"));
    for (name, expr) in &config.definitions {
        lines.push(format!("{pad}{name} = {};", indent_expr(expr, indent + 2)));
    }
    lines.push(format!("{pad}# --- end {} ---", set.name));
    lines.join("\n")
}

fn render_inputs(inputs: &IndexMap<String, String>, indent: usize) -> String {
    let entries = inputs
        .iter()
        .map(|(name, url)| format!("{name}.url = {};", nix_str(url)))
        .collect();
    render_attrs(entries, indent)
}

fn render_overlays(sets: &[&LoadedSet], indent: usize) -> String {
    let pad = " ".repeat(indent);
    let inner = " ".repeat(indent + 2);
    let mut lines = Vec::new();
    for set in sets {
        if set.config.overlays.is_empty() {
            continue;
        }
        lines.push(format!("{inner}# --- {} ---", set.name));
        for overlay in &set.config.overlays {
            lines.push(format!("{inner}{}", indent_expr(overlay, indent + 2)));
        }
        lines.push(format!("{inner}# --- end {} ---", set.name));
    }
    if lines.is_empty() {
        return "[ ]".to_string();
    }
    lines.insert(0, "[".to_string());
    lines.push(format!("{pad}]"));
    lines.join("\n")
}

fn append_merge(lines: &mut Vec<String>, prefix: &str, attr: &str, names: &[&str], op: &str) {
    if names.len() == 1 {
        lines.push(format!("{prefix}{attr} = {}.{attr};", names[0]));
        return;
    }
    let inner = format!("{prefix}  ");
    lines.push(format!("{prefix}{attr} ="));
    lines.push(format!("{inner}{}.{attr}", names[0]));
    for name in &names[1..] {
        lines.push(format!("{inner}{op} {name}.{attr}"));
    }
    if let Some(last) = lines.last_mut() {
        last.push(';');
    }
}

fn collect_inputs(base: &LoadedSet, selected: &[&LoadedSet]) -> IndexMap<String, String> {
    let mut inputs = base.config.flake_inputs.clone();
    for set in selected {
        for (name, url) in &set.config.flake_inputs {
            inputs.insert(name.clone(), url.clone());
        }
    }
    inputs
}

fn render_sandbox(all_sets: &[&LoadedSet], names: &[&str], options: &SandboxOptions) -> String {
    let inner = " ".repeat(12);
    let mut lines = Vec::new();
    let mut pkg_terms = vec!["sbx.commonTools".to_string()];
    pkg_terms.extend(names.iter().map(|name| format!("{name}.allowedPackages")));
    lines.push(format!("{inner}allowedPackages ="));
    lines.push(format!("{inner}  {}", pkg_terms[0]));
    for term in &pkg_terms[1..] {
        lines.push(format!("{inner}  ++ {term}"));
    }
    if let Some(last) = lines.last_mut() {
        last.push(';');
    }

    if let Some(dir) = &options.workspace_dir {
        lines.push(format!("{inner}workspaceDir = {};", nix_str(dir)));
    } else {
        lines.push(format!(
            "{inner}# Uncomment to always work in one directory, wherever you launch from:"
        ));
        lines.push(format!(
            "{inner}# workspaceDir = \"$HOME/projects/my-project\";"
        ));
    }

    if options.allow_nix {
        lines.push(format!("{inner}allowNix = true;"));
    } else {
        lines.push(format!(
            "{inner}# To let the agent run nix builds inside the sandbox, see README:"
        ));
        lines.push(format!("{inner}# allowNix = true;"));
    }
    if options.allow_unix_sockets {
        lines.push(format!("{inner}allowUnixSockets = true;"));
    } else {
        lines.push(format!("{inner}# allowUnixSockets = true;"));
    }
    if all_sets.iter().any(|set| set.config.java_proxy_integration) {
        lines.push(format!("{inner}javaProxyIntegration = true;"));
    }
    if !options.allow_headless_browsers.is_empty() {
        let engines = options
            .allow_headless_browsers
            .iter()
            .map(|engine| nix_str(engine))
            .collect::<Vec<_>>()
            .join(" ");
        lines.push(format!("{inner}allowHeadlessBrowsers = [ {engines} ];"));
    }

    for attr in [
        "rwDirs",
        "rwFiles",
        "roDirs",
        "roFiles",
        "maskedDirs",
        "maskedFiles",
    ] {
        append_merge(&mut lines, &inner, attr, names, "++");
    }
    lines.push(format!(
        "{inner}# Pass secrets as shell variable references (e.g. \"$TOKEN\"), not"
    ));
    lines.push(format!(
        "{inner}# via builtins.getEnv, so they expand at runtime and stay out of"
    ));
    lines.push(format!("{inner}# the /nix/store."));
    append_merge(&mut lines, &inner, "env", names, "//");
    lines.push(format!(
        "{inner}# opencode is multi-provider: keep the domains of the providers you"
    ));
    lines.push(format!("{inner}# configure, and drop the rest."));
    append_merge(&mut lines, &inner, "allowedDomains", names, "//");
    lines.join("\n")
}

fn render_inherit(names: &[&str], all_sets: &[&LoadedSet]) -> String {
    let mut exposed = vec!["pkgs".to_string(), "opencode-sandboxed".to_string()];
    for name in names.iter().map(|name| (*name).to_string()).chain(
        all_sets
            .iter()
            .flat_map(|set| set.config.definitions.keys().cloned()),
    ) {
        if !exposed.contains(&name) {
            exposed.push(name);
        }
    }
    format!("{}inherit {};", " ".repeat(10), exposed.join(" "))
}

fn render_flake(
    assets: &Assets,
    selected: &[&LoadedSet],
    options: &SandboxOptions,
) -> Result<String> {
    let all_sets: Vec<&LoadedSet> = std::iter::once(&assets.base)
        .chain(selected.iter().copied())
        .collect();
    let names: Vec<&str> = all_sets.iter().map(|set| set.name.as_str()).collect();
    let inputs = collect_inputs(&assets.base, selected);
    let set_blocks = all_sets
        .iter()
        .map(|set| render_set_block(set, 10))
        .collect::<Vec<_>>()
        .join("\n\n");
    let sandbox_text = render_sandbox(&all_sets, &names, options);
    let inherit_line = render_inherit(&names, &all_sets);
    let replacements = [
        ("@@INPUTS@@", render_inputs(&inputs, 2)),
        ("@@OVERLAYS@@", render_overlays(&all_sets, 6)),
        ("@@SET_BLOCKS@@", set_blocks),
        ("@@SANDBOX@@", sandbox_text),
        ("@@INHERIT@@", inherit_line),
    ];
    let template_path = assets.dir.join("flake.nix.template");
    let mut text = fs::read_to_string(&template_path)
        .with_context(|| format!("failed to read {}", template_path.display()))?;
    for (placeholder, value) in replacements {
        text = text.replace(placeholder, &value);
    }
    Ok(text)
}

fn find_in_path(program: &str) -> Option<PathBuf> {
    let path = std::env::var_os("PATH")?;
    std::env::split_paths(&path)
        .map(|dir| dir.join(program))
        .find(|candidate| candidate.is_file())
}

fn require_nixfmt() -> Result<PathBuf> {
    find_in_path("nixfmt").ok_or_else(|| anyhow!("nixfmt is required but was not found on PATH"))
}

fn format_nix(text: &str, nixfmt: &Path) -> Result<String> {
    let mut child = Command::new(nixfmt)
        .arg("-")
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .with_context(|| format!("failed to run {}", nixfmt.display()))?;
    child
        .stdin
        .as_mut()
        .ok_or_else(|| anyhow!("failed to open nixfmt stdin"))?
        .write_all(text.as_bytes())?;
    let output = child.wait_with_output()?;
    if !output.status.success() {
        let stderr = String::from_utf8_lossy(&output.stderr);
        bail!("nixfmt failed: {}", stderr.trim());
    }
    Ok(String::from_utf8(output.stdout)?)
}

fn print_sets(sets: &IndexMap<String, LoadedSet>, indent: &str) {
    let mut sorted: Vec<_> = sets.iter().collect();
    sorted.sort_by(|a, b| a.0.cmp(b.0));
    for (name, set) in sorted {
        println!("{indent}{name}: {}", set.config.description);
    }
}

fn print_guide(sets: &IndexMap<String, LoadedSet>) {
    let name = script_name();
    println!("Usage: {name} [OPTIONS] [SETS]...");
    println!();
    println!("Sets:");
    print_sets(sets, "  ");
    println!();
    println!("Use 'default' to generate the base configuration only.");
    println!("Use --tree to inspect filesystem access for the selected sets.");
    println!("A short preview is shown before writing; use -y to skip the prompt or --stdout to print the flake.");
    println!("Examples:");
    println!("  {name} rust");
    println!("  {name} rust c web");
    println!("  {name} default");
    println!("  {name} --allow-nix rust");
    println!("  {name} --stdout rust");
    println!("  {name} --tree rust");
}

#[derive(Default)]
struct TreeNode {
    labels: Vec<&'static str>,
    children: BTreeMap<String, TreeNode>,
}

fn extend_path_rules<'a>(
    rules: &mut Vec<(&'a str, &'static str)>,
    paths: &'a [String],
    label: &'static str,
) {
    for path in paths {
        rules.push((path.as_str(), label));
    }
}

fn split_path(path: &str) -> (String, Vec<String>) {
    let trimmed = path.trim_end_matches('/');
    if trimmed.is_empty() {
        return ("/".to_string(), Vec::new());
    }
    if let Some(rest) = trimmed.strip_prefix('/') {
        let parts = rest
            .split('/')
            .filter(|part| !part.is_empty())
            .map(str::to_string)
            .collect();
        return ("/".to_string(), parts);
    }
    let mut parts = trimmed.split('/').filter(|part| !part.is_empty());
    let root = parts.next().unwrap_or(".").to_string();
    (root, parts.map(str::to_string).collect())
}

fn insert_path(roots: &mut BTreeMap<String, TreeNode>, path: &str, label: &'static str) {
    let (root, parts) = split_path(path);
    let mut node = roots.entry(root).or_default();
    for part in parts {
        node = node.children.entry(part).or_default();
    }
    if !node.labels.contains(&label) {
        node.labels.push(label);
    }
}

fn root_order(root: &str) -> u8 {
    match root {
        "/" => 0,
        "$HOME" => 1,
        "$PWD" => 2,
        "~" => 3,
        _ => 4,
    }
}

fn render_tree_node(out: &mut String, node: &TreeNode, prefix: &str, connector: &str, name: &str) {
    let labels = if node.labels.is_empty() {
        String::new()
    } else {
        format!("  [{}]", node.labels.join(", "))
    };
    out.push_str(&format!("{prefix}{connector}{name}{labels}\n"));
    let child_prefix = format!(
        "{prefix}{}",
        if connector == "└── " {
            "    "
        } else {
            "│   "
        }
    );
    let children: Vec<_> = node.children.iter().collect();
    for (index, (child_name, child)) in children.iter().enumerate() {
        let child_connector = if index + 1 == children.len() {
            "└── "
        } else {
            "├── "
        };
        render_tree_node(out, child, &child_prefix, child_connector, child_name);
    }
}

fn print_tree(assets: &Assets, selected: &[&LoadedSet]) -> Result<()> {
    let all_sets: Vec<&LoadedSet> = std::iter::once(&assets.base)
        .chain(selected.iter().copied())
        .collect();
    let platform = if cfg!(target_os = "macos") {
        "darwin"
    } else {
        "linux"
    };
    let mut rules = Vec::new();
    for set in &all_sets {
        let config = &set.config;
        extend_path_rules(&mut rules, &config.rw_dirs, "rw");
        extend_path_rules(&mut rules, &config.rw_files, "rw");
        extend_path_rules(&mut rules, &config.ro_dirs, "ro");
        extend_path_rules(&mut rules, &config.ro_files, "ro");
        extend_path_rules(&mut rules, &config.masked_dirs, "masked");
        extend_path_rules(&mut rules, &config.masked_files, "masked");
    }
    let mut roots: BTreeMap<String, TreeNode> = BTreeMap::new();
    for (path, label) in rules {
        insert_path(&mut roots, path, label);
    }
    let mut out = format!("Filesystem access ({platform})\n");
    let mut root_list: Vec<_> = roots.iter().collect();
    root_list.sort_by(|a, b| {
        root_order(a.0)
            .cmp(&root_order(b.0))
            .then_with(|| a.0.cmp(b.0))
    });
    for (index, (name, node)) in root_list.iter().enumerate() {
        let connector = if index + 1 == root_list.len() {
            "└── "
        } else {
            "├── "
        };
        render_tree_node(&mut out, node, "", connector, name);
    }
    out.push_str("Unlabeled paths are not granted by the selected sets.\n");
    if let Err(err) = io::stdout().write_all(out.as_bytes()) {
        if err.kind() != io::ErrorKind::BrokenPipe {
            return Err(err.into());
        }
    }
    Ok(())
}

fn preview(
    sets: &[&str],
    options: &SandboxOptions,
    output: &Path,
    agents_path: &Path,
    write_agents: bool,
) {
    println!("Preview:");
    println!("  sets: {}", sets.join(", "));
    println!("  options: {}", options.summary());
    println!("  write {}", output.display());
    if write_agents {
        println!("  write {}", agents_path.display());
    } else {
        println!(
            "  skip {} (already exists; use --force to overwrite)",
            agents_path.display()
        );
    }
}

fn confirm() -> Result<bool> {
    print!("Are you sure? [y/N] ");
    io::stdout().flush()?;
    let mut answer = String::new();
    if io::stdin().read_line(&mut answer)? == 0 {
        return Ok(false);
    }
    let answer = answer.trim().to_ascii_lowercase();
    Ok(answer == "y" || answer == "yes")
}

fn select_sets<'a>(assets: &'a Assets, keys: &[String]) -> Result<Vec<&'a LoadedSet>> {
    let mut raw_keys = Vec::new();
    for key in keys {
        if !raw_keys.contains(key) {
            raw_keys.push(key.clone());
        }
    }
    let requested = if raw_keys.iter().any(|key| key == "default") {
        if raw_keys.len() > 1 {
            bail!("'default' cannot be combined with other sets");
        }
        Vec::new()
    } else {
        raw_keys
    };
    let unknown: Vec<&str> = requested
        .iter()
        .map(String::as_str)
        .filter(|key| !assets.sets.contains_key(*key))
        .collect();
    if !unknown.is_empty() {
        let known = assets.sets.keys().cloned().collect::<Vec<_>>().join(", ");
        bail!("unknown set(s): {} (known: {known})", unknown.join(", "));
    }
    Ok(requested
        .iter()
        .map(|key| assets.sets.get(key.as_str()).expect("validated set"))
        .collect())
}

fn main() -> Result<()> {
    let cli = Cli::parse();
    let assets = load_assets()?;

    if cli.list {
        print_sets(&assets.sets, "");
        return Ok(());
    }
    if cli.keys.is_empty() {
        print_guide(&assets.sets);
        return Ok(());
    }

    let selected = select_sets(&assets, &cli.keys)?;
    if cli.tree {
        print_tree(&assets, &selected)?;
        return Ok(());
    }
    let nixfmt = require_nixfmt()?;
    let options = SandboxOptions::from(&cli);
    let flake = format_nix(&render_flake(&assets, &selected, &options)?, &nixfmt)?;

    if cli.stdout {
        print!("{flake}");
        return Ok(());
    }

    if cli.output.exists() && !cli.force {
        bail!(
            "did nothing; {} already exists (use --force to overwrite)",
            cli.output.display()
        );
    }

    let agents_path = cli
        .output
        .parent()
        .unwrap_or_else(|| Path::new("."))
        .join("AGENTS.md");
    let agents_text = if agents_path.exists() && !cli.force {
        None
    } else {
        let template = assets.dir.join("AGENTS.md");
        Some(
            fs::read_to_string(&template)
                .with_context(|| format!("failed to read {}", template.display()))?,
        )
    };

    let set_names: Vec<&str> = std::iter::once(assets.base.name.as_str())
        .chain(selected.iter().map(|set| set.name.as_str()))
        .collect();
    preview(
        &set_names,
        &options,
        &cli.output,
        &agents_path,
        agents_text.is_some(),
    );
    if !cli.yes && !confirm()? {
        println!("aborted; nothing written");
        return Ok(());
    }

    fs::write(&cli.output, flake)
        .with_context(|| format!("failed to write {}", cli.output.display()))?;
    println!("wrote {}", cli.output.display());
    match agents_text {
        Some(text) => {
            fs::write(&agents_path, text)
                .with_context(|| format!("failed to write {}", agents_path.display()))?;
            println!("wrote {}", agents_path.display());
        }
        None => println!(
            "skipped {} (already exists; use --force to overwrite)",
            agents_path.display()
        ),
    }
    Ok(())
}

impl<'de> Deserialize<'de> for AllowedDomain {
    fn deserialize<D>(deserializer: D) -> std::result::Result<Self, D::Error>
    where
        D: Deserializer<'de>,
    {
        struct AllowedDomainVisitor;

        impl<'de> Visitor<'de> for AllowedDomainVisitor {
            type Value = AllowedDomain;

            fn expecting(&self, formatter: &mut fmt::Formatter) -> fmt::Result {
                formatter.write_str("\"*\" or a list of HTTP methods")
            }

            fn visit_str<E>(self, value: &str) -> std::result::Result<Self::Value, E>
            where
                E: de::Error,
            {
                if value == "*" {
                    Ok(AllowedDomain::AllMethods)
                } else {
                    Err(E::custom(format!(
                        "expected \"*\" or a list of methods, got string {value:?}"
                    )))
                }
            }

            fn visit_seq<A>(self, mut seq: A) -> std::result::Result<Self::Value, A::Error>
            where
                A: SeqAccess<'de>,
            {
                let mut methods = Vec::new();
                while let Some(method) = seq.next_element::<String>()? {
                    methods.push(method);
                }
                Ok(AllowedDomain::Methods(methods))
            }
        }

        deserializer.deserialize_any(AllowedDomainVisitor)
    }
}

impl From<&Cli> for SandboxOptions {
    fn from(cli: &Cli) -> Self {
        let allow_nix = cli.allow_nix;
        Self {
            allow_nix,
            allow_unix_sockets: cli.allow_unix_sockets || allow_nix,
            workspace_dir: cli.workspace_dir.clone(),
            allow_headless_browsers: cli.allow_headless_browsers.clone(),
        }
    }
}

impl SandboxOptions {
    fn summary(&self) -> String {
        let mut parts = Vec::new();
        if self.allow_nix {
            parts.push("allowNix".to_string());
        }
        if self.allow_unix_sockets {
            parts.push("allowUnixSockets".to_string());
        }
        if let Some(dir) = &self.workspace_dir {
            parts.push(format!("workspaceDir={dir}"));
        }
        if !self.allow_headless_browsers.is_empty() {
            parts.push(format!(
                "allowHeadlessBrowsers={}",
                self.allow_headless_browsers.join(",")
            ));
        }
        if parts.is_empty() {
            "none".to_string()
        } else {
            parts.join(", ")
        }
    }
}
