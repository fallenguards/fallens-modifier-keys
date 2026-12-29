"""Keeps the addon loadable on every client it is made for: WoW Forever, retail, Classic Era,
TBC Anniversary and MoP Classic.

  python3 tools/clients.py check        fails (exit 1) unless the toc names all five clients and every
                                        game name the shipped files use is listed in tools/clients.txt
                                        with the clients that have it:
                                        - globals (each file's "-- luacheck: read globals" lines, which
                                          luacheck holds complete): one some client lacks is read only
                                          behind a guard in each file that reads it ("if X then", "X and");
                                        - templates (a "...Template" or "UIPanel..." string, an XML
                                          inherits) and atlases (a "Word-Word-Word" string): every
                                          client must have each.
  python3 tools/clients.py scan [DIR]   looks each name up in every client's own UI source (DIR, one
                                        folder per Gethe/wow-ui-source branch, downloaded when missing),
                                        game strings and atlases (wago.tools, the installed builds), and
                                        rewrites tools/clients.txt. Run it on the garage box after using a
                                        new game name; read the result before committing it.
"""
import csv
import io
import os
import re
import sys
import tarfile
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOC = os.path.join(ROOT, "FallensModifierKeys.toc")
TABLE = os.path.join(ROOT, "tools", "clients.txt")
WOW = r"C:\Program Files (x86)\World of Warcraft" if os.name == "nt" else "/mnt/pc/wow"
AGENT = {"User-Agent": "addon-client-check"}

# client: source branch, interface numbers of its family, products in the game's .build.info
CLIENTS = {
    "era": ("classic_era", range(10000, 16000), ("wow_classic_era",)),
    "tbc": ("classic_anniversary", range(20000, 30000), ("wow_anniversary",)),
    "mop": ("classic", range(50000, 60000), ("wow_classic",)),
    "forever": ("forever", range(16000, 20000), ("wow_classic_beta", "wowf")),
    "retail": ("live", range(100000, 200000), ("wow",)),
}
ORDER = list(CLIENTS)
# the source copies: kept out of the temp folder, which is cleaned out by itself
SOURCES = os.path.join(os.path.expanduser("~"), ".cache", "wow-ui-source")
WHOLE = ".whole"
# files every client's source has (in one of these folders), and names each of them defines
PROOF = {"SecureHandlers.lua": ("Blizzard_RestrictedAddOnEnvironment", "Blizzard_FrameXML"),
         "SecureTemplates.lua": ("Blizzard_FrameXML",)}
PROOF_NAMES = ("SecureHandlerSetFrameRef", "SecureHandlerWrapScript", "SecureButton_GetModifiedAttribute")
TEMPLATE =re.compile(r"^(\w+Template|UIPanel\w+)$")
ATLAS = re.compile(r"^[A-Z][A-Za-z0-9]*(-[A-Za-z0-9]+){2,}$")
# a candidate string the scan found to be no game name at all: listed as "other" and left alone


def toc_lines():
    with open(TOC, encoding="utf-8") as f:
        return [line.rstrip("\r\n") for line in f]


def shipped(ext):
    return [os.path.join(ROOT, line.strip().replace("\\", "/")) for line in toc_lines()
            if line.strip().lower().endswith(ext) and not line.startswith("#")]


def read_text(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def code_of(path):
    return "\n".join(line for line in read_text(path).splitlines() if not line.lstrip().startswith("--"))


def read_globals(path):
    names = []
    for line in read_text(path).splitlines():
        m = re.match(r"\s*--\s*luacheck:\s*read globals\s+(.*)", line)
        if m:
            names += m.group(1).replace(",", " ").split()
    return names


def strings_used(path):
    """Candidate template and atlas names in a shipped file: kind -> names."""
    found = {"template": set(), "atlas": set()}
    text = read_text(path)
    if path.lower().endswith(".xml"):
        for value in re.findall(r'inherits="([^"]+)"', text):
            found["template"].update(v.strip() for v in value.split(",") if v.strip())
        return found
    for literal in re.findall(r'"([^"\\\n]*)"', code_of(path)):
        for part in literal.split(","):
            part = part.strip()
            if TEMPLATE.match(part):
                found["template"].add(part)
            elif ATLAS.match(part):
                found["atlas"].add(part)
    return found


def guarded(name, code):
    n = re.escape(name)
    return any(re.search(p, code) for p in (
        r"\bif\s+(not\s+)?\(?\s*" + n + r"\b", r"\b" + n + r"\s+and\b", r"\b" + n + r"\s+or\b",
        r"\b" + n + r"\s*[~=]=\s*nil", r"type\(\s*" + n + r"\s*\)"))


def load_table():
    table = {}
    for line in read_text(TABLE).splitlines():
        line = line.split("#", 1)[0].strip()
        if line:
            name, kind, *have = line.split()
            table[name] = (kind, set(h for h in have if h in CLIENTS))
    return table


def check():
    fails = []
    numbers = []
    for line in toc_lines():
        if line.startswith("## Interface:"):
            numbers = [int(n) for n in re.findall(r"\d+", line.split(":", 1)[1])]
    for client, (_, family, _) in CLIENTS.items():
        if not any(n in family for n in numbers):
            fails.append("the toc's Interface line names no %s number" % client)
    table = load_table()
    hint = "look it up in each client (python3 tools/clients.py scan) and list it"
    for path in shipped(".lua") + shipped(".xml"):
        rel = os.path.relpath(path, ROOT).replace("\\", "/")
        if path.endswith(".lua"):
            code = code_of(path)
            for name in read_globals(path):
                if name not in table:
                    fails.append("%s reads %s, which tools/clients.txt does not list: %s" % (rel, name, hint))
                    continue
                lacking = [c for c in ORDER if c not in table[name][1]]
                if lacking and not guarded(name, code):
                    fails.append("%s reads %s unguarded; %s lack%s it" % (
                        rel, name, ", ".join(lacking), "s" if len(lacking) == 1 else ""))
        for kind, names in strings_used(path).items():
            for name in sorted(names):
                if name not in table:
                    fails.append("%s uses the %s %s, which tools/clients.txt does not list: %s" % (
                        rel, kind, name, hint))
                    continue
                listed, have = table[name]
                lacking = [c for c in ORDER if c not in have]
                if listed != "other" and lacking:
                    fails.append("%s uses the %s %s, which %s lack%s" % (
                        rel, listed, name, ", ".join(lacking), "s" if len(lacking) == 1 else ""))
    for f in fails:
        print("FAIL " + f)
    print("CLIENTS: %s" % ("FAIL" if fails else "PASS"))
    return 1 if fails else 0


def builds():
    out = {}
    rows = [line.split("|") for line in read_text(os.path.join(WOW, ".build.info")).splitlines() if line.strip()]
    head = [h.split("!")[0] for h in rows[0]]
    vi, pi = head.index("Version"), head.index("Product")
    for row in rows[1:]:
        for client, (_, _, products) in CLIENTS.items():
            if row[pi] in products and row[vi]:
                out[client] = row[vi]
    return out


def fetch_branch(base, branch):
    where = os.path.join(base, branch)
    # a copy counts only with its mark and its files: a cleaned-out folder is downloaded again
    mark = os.path.join(where, WHOLE)
    if os.path.isfile(mark) and whole(where):
        return where
    url = "https://codeload.github.com/Gethe/wow-ui-source/tar.gz/refs/heads/" + branch
    with urllib.request.urlopen(urllib.request.Request(url, headers=AGENT)) as r:
        data = r.read()
    with tarfile.open(fileobj=io.BytesIO(data), mode="r:gz") as tar:
        for member in tar.getmembers():
            if member.isfile() and member.name.lower().endswith((".lua", ".xml", ".toc")):
                member.name = member.name.split("/", 1)[1]
                tar.extract(member, where, filter="data")
    with open(mark, "w", encoding="utf-8") as f:
        f.write(branch + "\n")
    return where


def whole(where):
    """A client's source copy still has the files every client ships."""
    return all(any(os.path.isfile(os.path.join(where, "Interface", "AddOns", folder, name)) for folder in folders)
               for name, folders in PROOF.items())


def index_source(where):
    defined, xml, used = set(), set(), {}
    for folder, _, files in os.walk(where):
        for file in files:
            with open(os.path.join(folder, file), encoding="utf-8", errors="replace") as f:
                text = f.read()
            if file.endswith(".xml"):
                xml.update(re.findall(r'\bname="([A-Za-z_]\w*)"', text))
                continue
            if "APIDocumentationGenerated" in folder:
                defined.update(re.findall(r'Namespace\s*=\s*"(\w+)"', text))
                if not re.search(r'Namespace\s*=\s*"', text):
                    defined.update(re.findall(r'Name\s*=\s*"(\w+)"', text))
                continue
            defined.update(re.findall(r"(?m)^\s*function\s+([A-Za-z_]\w*)\s*\(", text))
            defined.update(re.findall(r"(?m)^\s*([A-Za-z_]\w*)\s*=(?!=)", text))
            for name in re.findall(r"\b([A-Za-z_]\w*)\s*[(:.]", text):
                used[name] = used.get(name, 0) + 1
    return defined | xml, xml, used


def wago(table, build, column):
    url = "https://wago.tools/db2/%s/csv?build=%s&locale=enUS" % (table, build)
    with urllib.request.urlopen(urllib.request.Request(url, headers=AGENT)) as r:
        return {row[column] for row in csv.DictReader(io.StringIO(r.read().decode("utf-8", "replace")))}


def scan(base):
    names = {}
    for path in shipped(".lua") + shipped(".xml"):
        if path.endswith(".lua"):
            for n in read_globals(path):
                names[n] = "global"
        for kind, found in strings_used(path).items():
            for n in found:
                names.setdefault(n, kind)
    have = {n: set() for n in names}
    how = {n: {} for n in names}
    versions = builds()
    for client, (branch, _, _) in CLIENTS.items():
        where = fetch_branch(base, branch)
        defined, xml, used = index_source(where)
        missing = [n for n in PROOF_NAMES if n not in defined]
        if missing:
            print("NOT WRITTEN: the %s source in %s lacks %s, so it is no whole copy; tools/clients.txt is as it was"
                  % (client, where, ", ".join(missing)))
            return 1
        build = versions.get(client)
        strings = wago("GlobalStrings", build, "BaseTag") if build else set()
        atlases = {a.lower() for a in wago("UiTextureAtlasMember", build, "CommittedName")} if build else set()
        for n, kind in names.items():
            if kind == "template":
                found = "xml" if n in xml else None
            elif kind == "atlas":
                found = "atlas" if n.lower() in atlases else None
            elif n in defined:
                found = "defined"
            elif n in strings:
                found = "string"
            elif used.get(n, 0) >= 1:
                found = "used by the client"
            else:
                found = None
            if found:
                have[n].add(client)
                how[n][client] = found
        print("%s (%s, %s): %d of %d names" % (client, branch, build or "no build",
                                                sum(client in have[n] for n in names), len(names)))
    for n, kind in names.items():
        if kind in ("template", "atlas") and not have[n]:
            names[n] = "other"
    lines = ["# Game names the shipped files use, their kind, and the clients that have each (tools/clients.py).",
             "# Written by `python3 tools/clients.py scan`. A global some client lacks is read only behind a guard;",
             "# a template or atlas must be on every client; \"other\" is a string that is no game name.",
             "# Clients: " + " ".join(ORDER), ""]
    for n in sorted(names, key=lambda x: (names[x], x)):
        found = [c for c in ORDER if c in have[n]]
        note = ""
        if names[n] != "other" and len(found) < len(ORDER):
            note = "  # lacking: " + ", ".join(c for c in ORDER if c not in have[n])
        lines.append(("%-40s %-9s %s" % (n, names[n], " ".join(found))).rstrip() + note)
    with open(TABLE, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    for n in sorted(names):
        if names[n] != "other" and len(have[n]) < len(ORDER):
            print("  %-40s %s" % (n, ", ".join("%s: %s" % (c, how[n].get(c, "absent")) for c in ORDER)))
    print("wrote " + os.path.relpath(TABLE, ROOT))


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "scan":
        sys.exit(scan(sys.argv[2] if len(sys.argv) > 2 else SOURCES))
    if len(sys.argv) > 1 and sys.argv[1] == "check":
        sys.exit(check())
    print(__doc__)
    sys.exit(2)
