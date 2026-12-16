#!/usr/bin/env bash
# Install LainFpv. By default this downloads the latest Linux release.
# ./install.sh --from-source builds the C++ GDExtension (release, unless --debug).
# git-lfs is not used; every asset is a normal git blob.
set -euo pipefail

ROOT=""
if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
  ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi
godot_bin=""
download_tmp=""
FROM_SOURCE=0
DEBUG_BUILD=0
RELEASE_API="https://api.github.com/repos/levks787-star/LainFpv/releases/latest"
RELEASE_ASSET="LainFpv-linux-x86_64.tar.gz"
REPO_URL="https://github.com/levks787-star/LainFpv.git"

die() {
  echo "install.sh: $*" >&2
  exit 1
}

need_root() {
  if [[ "$(id -u)" -eq 0 ]]; then
    "$@"
  elif command -v sudo >/dev/null 2>&1; then
    sudo "$@"
  else
    die "нужны права root (пакет sudo) либо запуск от root."
  fi
}

on_arch_like() {
  [[ -r /etc/os-release ]] || return 1
  grep -Eq '^(ID|ID_LIKE)=.*\barch\b' /etc/os-release
}

package_version_is_48() {
  local ver="$1"
  [[ "$ver" == 4.8 || "$ver" == 4.8-* || "$ver" == 4.8.* ]]
}

binary_version_is_48() {
  local bin="$1"
  local ver=""
  [[ -n "$bin" && -x "$bin" ]] || return 1
  ver="$("$bin" --version 2>/dev/null | head -n 1 || true)"
  [[ "$ver" == 4.8* ]]
}

arch_godot_package_version() {
  pacman -Si godot 2>/dev/null | awk -F': +' '/^Version[[:space:]]*:/ { print $2; exit }'
}

arch_godot_depends() {
  pacman -Si godot 2>/dev/null | awk '
    /^Depends On/ {
      sub(/^Depends On[[:space:]]*:[[:space:]]*/, "")
      line = $0
      while (getline) {
        if ($0 ~ /^[[:space:]]/) {
          line = line " " $0
        } else {
          break
        }
      }
      print line
      exit
    }
  '
}

install_runtime_packages() {
  local pkgs=(curl ca-certificates tar xz unzip libglvnd libx11 libxcursor libxinerama libxrandr libxi libxext libxrender alsa-lib libxkbcommon)
  echo "Ставлю пакеты для запуска: ${pkgs[*]}"
  need_root pacman -S --needed --noconfirm "${pkgs[@]}"
}

install_arch_packages() {
  local pkgs=(git base-devel python scons pkgconf curl unzip ca-certificates)
  local godot_ver=""
  local dep_line=""
  local -a deps=()

  echo "Ставлю пакеты Arch: ${pkgs[*]}"
  need_root pacman -S --needed --noconfirm "${pkgs[@]}"

  godot_ver="$(arch_godot_package_version || true)"
  if package_version_is_48 "$godot_ver"; then
    echo "Пакет extra/godot — ${godot_ver}. Ставлю его."
    need_root pacman -S --needed --noconfirm godot
    return 0
  fi

  echo "Пакет extra/godot (${godot_ver:-нет в репозитории}) не 4.8."
  echo "Ставлю его библиотеки и дальше скачаю официальный бинарник Godot 4.8."
  dep_line="$(arch_godot_depends || true)"
  if [[ -n "$dep_line" && "$dep_line" != "None" ]]; then
    read -r -a deps <<< "$dep_line"
    need_root pacman -S --needed --noconfirm "${deps[@]}"
  fi
}

cleanup_download() {
  if [[ -n "$download_tmp" && -d "$download_tmp" ]]; then
    rm -rf "$download_tmp"
  fi
  download_tmp=""
}

download_official_godot() {
  local url="https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip"
  local dest="$HOME/.local/opt/lainfpv"
  local archive=""
  local unpacked=""
  local found=""

  command -v curl >/dev/null 2>&1 || die "нужен curl, чтобы скачать Godot 4.8."
  command -v unzip >/dev/null 2>&1 || die "нужен unzip, чтобы распаковать Godot 4.8."
  mkdir -p "$dest"

  if binary_version_is_48 "$dest/godot"; then
    godot_bin="$dest/godot"
    echo "Уже есть Godot 4.8: $godot_bin"
    return 0
  fi

  echo "Скачиваю Godot 4.8 stable..."
  download_tmp="$(mktemp -d)"
  trap cleanup_download EXIT
  archive="$download_tmp/godot.zip"
  unpacked="$download_tmp/unpacked"
  mkdir -p "$unpacked"
  curl -fL --retry 3 --retry-delay 2 -o "$archive" "$url"
  unzip -q "$archive" -d "$unpacked"
  found="$(find "$unpacked" -type f -name 'Godot_v4.8*' ! -name '*.zip' -print -quit)"
  [[ -n "$found" ]] || die "в архиве Godot нет бинарника Godot_v4.8*."
  install -m 755 "$found" "$dest/godot"
  cleanup_download
  trap - EXIT

  if ! binary_version_is_48 "$dest/godot"; then
    echo "Godot скачан, но не запускается. Недостающие библиотеки:" >&2
    ldd "$dest/godot" | awk '/not found/' >&2 || true
    die "бинарник Godot 4.8 не запускается."
  fi
  godot_bin="$dest/godot"
  echo "Godot 4.8: $godot_bin"
}

ensure_godot() {
  local candidate=""

  if [[ -n "${GODOT:-}" ]]; then
    candidate="$GODOT"
  elif command -v godot >/dev/null 2>&1; then
    candidate="$(command -v godot)"
  elif [[ -x "$HOME/.local/opt/lainfpv/godot" ]]; then
    candidate="$HOME/.local/opt/lainfpv/godot"
  fi

  if [[ -n "$candidate" ]] && binary_version_is_48 "$candidate"; then
    godot_bin="$candidate"
    echo "Godot 4.8: $godot_bin"
    return 0
  fi

  download_official_godot
}

job_count() {
  local jobs=""
  local mem_kb=""

  if [[ -n "${LAINFPV_JOBS:-}" ]]; then
    jobs="$LAINFPV_JOBS"
  else
    jobs="$(nproc)"
    mem_kb="$(awk '/MemAvailable:/ { print $2 }' /proc/meminfo)"
    # Linking godot-cpp spikes RAM. Stay at two jobs below about 16 GiB available.
    if [[ "${mem_kb:-0}" -lt 16000000 && "$jobs" -gt 2 ]]; then
      jobs=2
    fi
  fi

  if ! [[ "$jobs" =~ ^[0-9]+$ ]] || [[ "$jobs" -lt 1 ]]; then
    die "LAINFPV_JOBS должно быть целым числом больше нуля."
  fi
  echo "$jobs"
}

build_extension() {
  local jobs="$1"
  if [[ "$DEBUG_BUILD" == 1 ]]; then
    echo "Собираю GDExtension (template_debug, -j${jobs}). Первая сборка godot-cpp долгая."
    scons target=template_debug arch=x86_64 -j"$jobs"
    [[ -f "$ROOT/game/bin/libyardfpv.linux.template_debug.x86_64.so" ]] \
      || die "не собралась debug-библиотека."
  fi
  echo "Собираю GDExtension (template_release, -j${jobs})."
  scons target=template_release arch=x86_64 -j"$jobs"
  [[ -f "$ROOT/game/bin/libyardfpv.linux.template_release.x86_64.so" ]] \
    || die "не собралась release-библиотека."
}

import_project() {
  local list="$ROOT/game/.godot/extension_list.cfg"
  echo "Импортирую проект в Godot, чтобы подхватить GDExtension..."
  if "$godot_bin" --headless --import --path "$ROOT/game"; then
    echo "Импорт готов."
    return 0
  fi
  if [[ -s "$list" ]]; then
    echo "Импорт закрылся с ошибкой после записи списка расширений. Без дисплея так бывает."
    return 0
  fi
  echo "Предупреждение: список расширений не записан. lainfpv повторит импорт при первом запуске." >&2
}

ensure_path_snippet() {
  local marker="# Added by LainFpv install.sh"
  # Written verbatim into the shell rc file, so the variables expand on the user's next shell.
  # shellcheck disable=SC2016
  local line='case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) export PATH="$HOME/.local/bin:$PATH" ;; esac'
  local f
  for f in "$HOME/.profile" "$HOME/.bashrc"; do
    if [[ -f "$f" ]] && grep -qF "$marker" "$f"; then
      continue
    fi
    if [[ -f "$f" ]] && grep -q '\.local/bin' "$f"; then
      continue
    fi
    touch "$f"
    printf '\n%s\n%s\n' "$marker" "$line" >> "$f"
  done
}

install_launcher() {
  local bin_dir="$HOME/.local/bin"
  local data_home="${XDG_DATA_HOME:-$HOME/.local/share}"
  local app_dir="$data_home/applications"
  local icon_dir="$data_home/icons/hicolor/scalable/apps"
  local launcher="$bin_dir/lainfpv"
  local desktop="$app_dir/lainfpv.desktop"
  local icon="$icon_dir/lainfpv.svg"
  local godot_q=""
  local root_q=""
  local exec_line=""

  mkdir -p "$bin_dir" "$app_dir" "$icon_dir"
  install -m 644 "$ROOT/game/icon.svg" "$icon"
  godot_q="$(printf '%q' "$godot_bin")"
  root_q="$(printf '%q' "$ROOT")"

  cat > "$launcher" << EOF
#!/usr/bin/env bash
set -euo pipefail
GODOT=$godot_q
ROOT=$root_q
if [[ ! -s "\$ROOT/game/.godot/extension_list.cfg" ]]; then
  "\$GODOT" --headless --import --path "\$ROOT/game" || true
fi
exec "\$GODOT" --path "\$ROOT/game" "\$@"
EOF
  chmod 755 "$launcher"

  exec_line="$launcher"
  if [[ "$launcher" == *[[:space:]]* ]]; then
    exec_line="\"$launcher\""
  fi

  cat > "$desktop" << EOF
[Desktop Entry]
Version=1.0
Type=Application
Name=LainFpv
GenericName=FPV simulator
Comment=Симулятор FPV-квадрокоптера
Exec=$exec_line
Icon=$icon
Terminal=false
Categories=Game;Simulation;
Keywords=fpv;drone;quadcopter;simulator;
StartupNotify=true
EOF

  if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$app_dir" >/dev/null 2>&1 || true
  fi

  ensure_path_snippet
  echo "Команда: $launcher"
  echo "Пункт меню: $desktop"
}

install_binary_launcher() {
  local game_bin="$1"
  local icon_src="$2"
  local bin_dir="$HOME/.local/bin"
  local data_home="${XDG_DATA_HOME:-$HOME/.local/share}"
  local app_dir="$data_home/applications"
  local icon_dir="$data_home/icons/hicolor/scalable/apps"
  local launcher="$bin_dir/lainfpv"
  local desktop="$app_dir/lainfpv.desktop"
  local icon="$icon_dir/lainfpv.svg"
  local game_q=""
  local exec_line=""
  local icon_line=""

  mkdir -p "$bin_dir" "$app_dir"
  game_q="$(printf '%q' "$game_bin")"
  cat > "$launcher" << EOF
#!/usr/bin/env bash
set -euo pipefail
exec $game_q "\$@"
EOF
  chmod 755 "$launcher"
  exec_line="$launcher"
  if [[ "$launcher" == *[[:space:]]* ]]; then
    exec_line="\"$launcher\""
  fi
  if [[ -f "$icon_src" ]]; then
    mkdir -p "$icon_dir"
    install -m 644 "$icon_src" "$icon"
    icon_line="Icon=$icon"
  fi
  cat > "$desktop" << EOF
[Desktop Entry]
Version=1.0
Type=Application
Name=LainFpv
GenericName=FPV simulator
Comment=Симулятор FPV-квадрокоптера
Exec=$exec_line
${icon_line}
Terminal=false
Categories=Game;Simulation;
Keywords=fpv;drone;quadcopter;simulator;
StartupNotify=true
EOF
  if command -v update-desktop-database >/dev/null 2>&1; then
    update-desktop-database "$app_dir" >/dev/null 2>&1 || true
  fi
  ensure_path_snippet
  echo "Команда: $launcher"
  echo "Пункт меню: $desktop"
}

download_release() {
  local json=""
  local url=""
  local archive=""
  local dest=""
  local bin=""

  command -v curl >/dev/null 2>&1 || return 1
  command -v tar >/dev/null 2>&1 || return 1
  echo "Ищу последний релиз LainFpv..."
  if ! json="$(curl -fsSL -H "Accept: application/vnd.github+json" "$RELEASE_API")"; then
    return 1
  fi
  url="$(printf '%s\n' "$json" | awk -F'"' -v asset="$RELEASE_ASSET" '$2 == "browser_download_url" && index($4, asset) { print $4; exit }')"
  if [[ -z "$url" ]]; then
    return 1
  fi
  echo "Скачиваю $url"
  download_tmp="$(mktemp -d)"
  archive="$download_tmp/$RELEASE_ASSET"
  curl -fL --retry 3 --retry-delay 2 -o "$archive" "$url"
  dest="$HOME/.local/opt/lainfpv"
  rm -rf "$dest"
  mkdir -p "$dest"
  tar -xzf "$archive" -C "$dest"
  bin="$(find "$dest" -type f -name 'LainFpv*.x86_64' -print -quit)"
  if [[ -z "$bin" ]]; then
    rm -rf "$download_tmp"
    download_tmp=""
    return 1
  fi
  chmod 755 "$bin"
  install_binary_launcher "$bin" "$dest/icon.svg"
  rm -rf "$download_tmp"
  download_tmp=""
}

ensure_source_tree() {
  if [[ -n "$ROOT" && -e "$ROOT/.git" && -f "$ROOT/SConstruct" ]]; then
    return 0
  fi
  local dest="$HOME/.local/src/LainFpv"
  echo "Клонирую исходники в $dest"
  if [[ ! -d "$dest/.git" ]]; then
    git clone --recurse-submodules "$REPO_URL" "$dest"
  else
    git -C "$dest" pull --ff-only origin main
    git -C "$dest" submodule update --init --recursive
  fi
  ROOT="$dest"
}

install_from_source() {
  local jobs=""
  ensure_source_tree
  cd "$ROOT"
  if [[ ! -e "$ROOT/.git" ]]; then
    die "godot-cpp лежит субмодулем: нужен git-клон."
  fi
  if on_arch_like && command -v pacman >/dev/null 2>&1; then
    install_arch_packages
  elif command -v scons >/dev/null 2>&1 && command -v g++ >/dev/null 2>&1; then
    echo "pacman не найден: это не Arch. Собираю уже установленными scons и g++." >&2
  else
    die "сборка из исходников на Arch ставит зависимости через pacman."
  fi
  command -v scons >/dev/null 2>&1 || die "scons не установлен."
  command -v g++ >/dev/null 2>&1 || die "g++ не установлен."
  echo "Забираю субмодуль godot-cpp..."
  git submodule update --init --recursive
  ensure_godot
  jobs="$(job_count)"
  build_extension "$jobs"
  install_launcher
  import_project
  echo
  if [[ "$DEBUG_BUILD" == 1 ]]; then
    echo "Собраны debug и release. Редактор Godot запускается командой lainfpv."
  else
    echo "Собрана release-библиотека. Для редактора Godot запустите ./install.sh --debug."
  fi
  echo "LainFpv установлен. Запуск: lainfpv"
  echo "Если команда не находится, откройте новый терминал: в PATH добавлен ~/.local/bin."
}

main() {
  local arg=""
  for arg in "$@"; do
    case "$arg" in
      --from-source) FROM_SOURCE=1 ;;
      --debug) DEBUG_BUILD=1 ; FROM_SOURCE=1 ;;
      -h | --help)
        echo "install.sh [--from-source] [--debug]"
        echo "Без аргументов скачивает последний релиз. --from-source собирает release, --debug ещё и debug."
        exit 0
        ;;
      *)
        die "неизвестный аргумент: $arg"
        ;;
    esac
  done
  if [[ "$(uname -m)" != "x86_64" ]]; then
    die "сборка рассчитана на linux x86_64 (в yardfpv.gdextension нет других архитектур)."
  fi
  if [[ "$FROM_SOURCE" == 0 ]]; then
    if on_arch_like && command -v pacman >/dev/null 2>&1; then
      install_runtime_packages
    elif ! command -v curl >/dev/null 2>&1 || ! command -v tar >/dev/null 2>&1; then
      die "нужны curl и tar, чтобы скачать релиз."
    else
      echo "pacman не найден: скачиваю релиз уже установленными curl и tar." >&2
    fi
    if download_release; then
      echo
      echo "LainFpv установлен из релиза. Запуск: lainfpv"
      echo "Если команда не находится, откройте новый терминал: в PATH добавлен ~/.local/bin."
      return 0
    fi
    echo "Готового релиза ещё нет или скачать его не удалось. Собираю из исходников (--from-source)."
  fi
  install_from_source
}

if [[ -z "${BASH_SOURCE[0]:-}" || "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi
