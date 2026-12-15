# YardFPV

Симулятор FPV-квадрокоптера. Этот этап — каркас и первый полёт: один 5-дюймовый фристайл, режим acro, физика на C++ (GDExtension).

Движок: **Godot 4.8 stable**. Биндинги: **godot-cpp 10.0.1-stable** (тег синхронизирован с Godot 4.8). С 10.x у godot-cpp больше нет веток `4.x`; субмодуль закреплён на коммите тега `10.0.1-stable`, в `.gitmodules` указана ветка `master`. В `SConstruct` передаётся `api_version=4.8`. Не обновляйте субмодуль через `git submodule update --remote`.

## Установка на Arch Linux

Сборка расширения:

```bash
sudo pacman -S --needed git scons gcc python pkgconf
```

`python` — это Python 3. `gcc` даёт `g++`. `clang` по желанию: `sudo pacman -S clang`, затем `scons use_llvm=yes ...`.

### Godot 4.8

На декабрь 2026 в Extra пакет `godot` — это **4.7.2**. Он не загрузит расширение, собранное под API 4.8. Проверка:

```bash
godot --version
```

Нужна строка, которая начинается с `4.8.stable`. Если пакет Extra уже обновился до 4.8, хватит `sudo pacman -S --needed godot`. Иначе поставьте официальный бинарник:

```bash
mkdir -p "$HOME/opt/godot"
curl -L -o /tmp/godot-4.8.zip \
  https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip
unzip -o /tmp/godot-4.8.zip -d "$HOME/opt/godot"
chmod +x "$HOME/opt/godot/Godot_v4.8-stable_linux.x86_64"
```

Дальше в командах `godot` — это этот файл (добавьте каталог в `PATH` или вызывайте по полному пути). Альтернатива из AUR: пакет `godot-bin` (конфликтует с `extra/godot`).

## Сборка

Из корня репозитория:

```bash
git clone --recurse-submodules https://origin.cursor.com/git/tav8585/tmp-baa74e92c92776de.git
cd tmp-baa74e92c92776de
git submodule update --init --recursive

scons target=template_debug arch=x86_64 -j2
scons target=template_release arch=x86_64 -j2
```

Первый запуск компилирует godot-cpp, это долго. На машине с 12 ГБ ОЗУ лучше `-j2`: линковка godot-cpp ест память. Редактор Godot грузит **debug**-библиотеку (`template_debug`). **Release** нужна для экспортного шаблона. Библиотеки появятся в `game/bin/`.

Проверка модели полёта без Godot:

```bash
scons flight-test
./bin/test_flight
```

## Запуск

```bash
godot --path game
```

Или откройте `game/project.godot` и нажмите F5.

Первый запуск лучше сделать из редактора (`godot --path game` или F5). Godot при этом находит `yardfpv.gdextension` и записывает список расширений. Пока список не создан, headless-запуск не видит класс `DroneBody`.

Дымовой прогон и самопроверка (висение, полный крен, касание земли):

```bash
godot --headless --path game --quit-after 60
godot --headless --path game -- --self-test
```

`SELFTEST PASS` и код выхода 0 — сцена и расширение в порядке. Если редактор ещё ни разу не открывали, один раз выполните `godot --headless --import --path game` (на машине без дисплея процесс может оборваться уже после импорта — список расширений к этому моменту записан).

## Radiomaster Pocket

1. При подключении USB на радио выберите **USB Joystick**, не USB Storage.
2. EdgeTX виден Godot как обычный HID. Оси читаются через `Input.get_joy_axis`.
3. Порядок по умолчанию **AETR** в `game/config/radio.cfg`: ось 0 — крен, 1 — тангаж, 2 — газ, 3 — рыскание. `device.id = -1` берёт первый джойстик.
4. Оверлей слева показывает имя устройства, сырые оси −1..1, кнопки и уже отображённые стики.
5. После флага invert: крен **+** вправо, тангаж **+** от себя (нос вниз), рыскание **+** вправо. Если стик от себя даёт отрицательный тангаж, в секции `[invert]` поставьте `pitch=true` (так же для `roll`, `yaw`, `throttle`).
6. Газ −1..1 переводится в 0..1 (нижняя точка стика = −1 = нулевой газ). Мёртвая зона (`deadband`, по умолчанию 0.04) только на крене, тангаже и рыскании, потом остаток растягивается до полного стика.
7. Сброс на точку спавна: кнопка джойстика `buttons.reset` (по умолчанию 0) и физическая клавиша **R** (позиция клавиши, не буква в русской раскладке).
8. Клавиша **V** переключает FPV и простую камеру сзади. С клавиатуры аппарат не летает.

## Что уже настроено

- Пресет `game/config/5inch_freestyle.json`: масса 0,58 кг, тяга мотора 9,25 Н, TWR около 6,5:1. Газ висения считается как `mass * 9.80665 / (4 * max_thrust)` и для этого файла равен **0,154**.
- Rates Betaflight (формула `applyBetaflightRates`): крен и тангаж RC Rate 1,0 / Super 0,73 / Expo 0,10 → **741 °/с** на полном стике; рыскание 1,0 / 0,70 / 0,0 → **667 °/с**. Потолок сетпоинта 1998 °/с, как в прошивке.
- Физика внутри шага Godot (60 Гц) идёт с шагом **1 мс (1000 Гц)**, не больше 32 подшагов за кадр.
- Камера жёстко на раме, наклон **35°** вверх. `Camera3D.fov = 115` и `keep_aspect = KEEP_WIDTH`: это **горизонтальные** 115°. На 16:9 вертикаль около 83°.
- Удар быстрее 2 м/с: отскок (restitution 0,4) и случайная раскрутка. На 0,35 с PID отпускает стики, затем 0,25 с возвращает управление. Медленное касание гасит скорость в поверхность, чтобы квад мог лежать на земле. Отдельного состояния «разбился» нет.
- Смеситель всегда делает десатурацию в духе airmode. Линейное сопротивление воздуха слабое (0,12 Н на м/с).

Квад — свои примитивы Godot, порядка 300 треугольников. Чужие модели и текстуры не используются.

## Windows позже

Та же версия Godot 4.8, Python, SCons и Visual Studio 2022 (Desktop C++) или MinGW. Из корня репозитория, с уже инициализированным субмодулем:

```bash
scons platform=windows target=template_debug arch=x86_64
scons platform=windows target=template_release arch=x86_64
```

Пути к `.dll` уже записаны в `game/yardfpv.gdextension`. Открывается тот же `game/project.godot`.
