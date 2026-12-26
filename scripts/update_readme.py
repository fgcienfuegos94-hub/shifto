#!/usr/bin/env python3
"""Actualiza automaticamente las secciones dinamicas de README.md."""

from datetime import date
import os
import re
import subprocess
from urllib.parse import quote

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
README_PATH = os.path.join(ROOT, "README.md")
PUBSPEC_PATH = os.path.join(ROOT, "pubspec.yaml")
DB_HELPER_PATH = os.path.join(ROOT, "lib", "data", "db_helper.dart")
FENCE = "`" * 3

FILE_DESCRIPTIONS = {
    "main.dart": "Entrada principal, estado global, navegacion y pantallas (Mes, Año, Resumen, Ajustes)",
    "data/db_helper.dart": "Base de datos SQLite local, migraciones, festivos offline y copias de seguridad",
    "data/backup_codec.dart": "Codificador/decodificador .shiftobackup con zlib y checksum FNV-1a",
    "data/partner_codec.dart": "Codificador/decodificador .shifto y QR para Modo Pareja sin notas privadas",
    "data/calendar_importer.dart": "Parser RFC 5545 para archivos .ics y agrupacion inteligente de eventos",
    "data/month_card_exporter.dart": "Renderizador Canvas en PNG (1080x1360) para compartir el mes limpio",
    "data/native_sync.dart": "Puente MethodChannel hacia Kotlin (widgets 4x1/4x4, alarmas y calendarios)",
    "l10n/app_strings.dart": "Cadenas localizadas (ES, EN, FR, DE, IT, PT)",
    "theme/shifto_theme.dart": "Sistema de 6 estilos visuales en modo claro y oscuro",
    "widgets/modals.dart": "Modales de turnos, patrones, Modo Pareja, QR, importador, guias y backup",
    "data/billing_service.dart": "Google Play Billing (compra unica Pro, restauracion y cache offline)",
    "widgets/onboarding_screen.dart": "Bienvenida inicial de 3 pantallas en 6 idiomas",
    "widgets/pro_paywall_sheet.dart": "Modal de desbloqueo Shifto Pro y restauracion de compra",
    "widgets/phase2_sheets.dart": "Modales de tarjeta PNG, buscador de libres juntos, cambios y horas extra",
}


def read_text(path: str) -> str:
    return open(path, encoding="utf-8").read() if os.path.exists(path) else ""


def get_app_version() -> str:
    m = re.search(r"^version:\s*([^\s#]+)", read_text(PUBSPEC_PATH), re.M)
    return m.group(1).strip() if m else "0.0.0"


def get_db_version() -> str:
    m = re.search(r"version:\s*(\d+)", read_text(DB_HELPER_PATH))
    return m.group(1) if m else "1"


def build_lib_tree():
    lib_dir = os.path.join(ROOT, "lib")
    dart_files = []
    for base, _, files in os.walk(lib_dir):
        for fn in sorted(files):
            if fn.endswith(".dart"):
                rel = os.path.relpath(os.path.join(base, fn), lib_dir).replace("\\", "/")
                dart_files.append(rel)
    dart_files.sort(key=lambda p: (p.count("/"), p))

    by_folder = {}
    for rel in dart_files:
        folder = os.path.dirname(rel)
        by_folder.setdefault(folder, []).append(rel)

    lines = [f"{FENCE}text", "lib/"]
    root_files = by_folder.pop("", [])
    folders = sorted(by_folder.keys())

    for idx, rel in enumerate(root_files):
        is_last = (idx == len(root_files) - 1) and not folders
        branch = "└── " if is_last else "├── "
        desc = FILE_DESCRIPTIONS.get(rel, "")
        suffix = f"  # {desc}" if desc else ""
        lines.append(f"{branch}{os.path.basename(rel)}{suffix}")

    for f_idx, folder in enumerate(folders):
        is_last_folder = f_idx == len(folders) - 1
        f_branch = "└── " if is_last_folder else "├── "
        lines.append(f"{f_branch}{folder}/")
        prefix = "    " if is_last_folder else "│   "
        items = sorted(by_folder[folder])
        for i_idx, rel in enumerate(items):
            i_branch = "└── " if i_idx == len(items) - 1 else "├── "
            desc = FILE_DESCRIPTIONS.get(rel, "")
            suffix = f"  # {desc}" if desc else ""
            lines.append(f"{prefix}{i_branch}{os.path.basename(rel)}{suffix}")

    lines.append(FENCE)
    return "\n".join(lines), len(dart_files)


def build_changelog() -> str:
    try:
        out = subprocess.check_output(
            ["git", "log", "-n", "10", "--pretty=format:- `%h` (%ad) — %s", "--date=short"],
            cwd=ROOT,
            stderr=subprocess.DEVNULL,
            text=True,
        ).strip()
        return out if out else "- Sin commits registrados todavía."
    except Exception:
        return "- Historial Git no disponible en este entorno."


def replace_section(content: str, tag: str, body: str) -> str:
    pattern = re.compile(
        rf"(<!-- AUTO:START:{tag} -->).*?(<!-- AUTO:END:{tag} -->)",
        re.S,
    )
    if not pattern.search(content):
        return content
    return pattern.sub(lambda m: f"{m.group(1)}\n{body}\n{m.group(2)}", content, count=1)


def main() -> None:
    if not os.path.exists(README_PATH):
        raise SystemExit("ERROR: No existe README.md en la raíz del proyecto.")

    version = get_app_version()
    db_ver = get_db_version()
    tree_block, dart_count = build_lib_tree()
    changelog_block = build_changelog()
    today_str = date.today().isoformat()
    ver_badge = quote(version, safe="")

    meta_block = "\n".join([
        f"![Versión](https://img.shields.io/badge/versión-{ver_badge}-E5A93B?style=flat-square)",
        "![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?style=flat-square)",
        "![Privacidad](https://img.shields.io/badge/100%25%20Offline-Sin%20servidores-5C8D73?style=flat-square)",
        f"![SQLite](https://img.shields.io/badge/SQLite-Esquema%20v{db_ver}-4A6FA5?style=flat-square)",
        "",
        f"> **Estado del proyecto:** `v{version}` · **Archivos Dart:** `{dart_count}` · **Última actualización:** `{today_str}`",
    ])

    readme = read_text(README_PATH)
    updated = replace_section(readme, "META", meta_block)
    updated = replace_section(updated, "TREE", tree_block)
    updated = replace_section(updated, "CHANGELOG", changelog_block)

    if updated != readme:
        with open(README_PATH, "w", encoding="utf-8") as f:
            f.write(updated)
        print(f"OK: README.md actualizado (v{version}, SQLite v{db_ver}, {dart_count} archivos Dart).")
    else:
        print("OK: README.md ya estaba al día.")


if __name__ == "__main__":
    main()
