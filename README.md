# Halcyon Sun Fix · Солнце Халкиона

**Исправление запуска для русского издания «Новый Диск» (2004) на Windows.** Помогает, если игра вылетает с ошибкой чтения памяти по адресу `0043107B`, не открывает `default.flo` или закрывает HSLauncher после проверки видеокарты.

[![Скачать офлайн-версию](https://img.shields.io/badge/Скачать-для_Windows-176B47?style=for-the-badge&logo=github)](https://github.com/EstySD/HalcyonSunFix/releases/latest/download/HalcyonSunFix-Offline.exe)
[Все версии](https://github.com/EstySD/HalcyonSunFix/releases) · [Сообщить об ошибке](https://github.com/EstySD/HalcyonSunFix/issues/new) · [English](#english)

## Как запустить игру

1. Закройте игру и лаунчер. Скачайте **[HalcyonSunFix-Offline.exe](https://github.com/EstySD/HalcyonSunFix/releases/latest/download/HalcyonSunFix-Offline.exe)** (9,1 МиБ). Внутри уже есть графические библиотеки.
2. Откройте скачанный файл. Нажмите **Обзор** и выберите **HSLauncher.exe** в папке установленной игры. Если положить утилиту рядом с лаунчером, она найдёт его сама.
3. Нажмите **Установить исправление**, затем **Запустить лаунчер**. В лаунчере выберите **Новая игра** или продолжите сохранённую игру.

В следующий раз открывайте **HSLauncher.exe**. Он передаёт игре номер эпизода и точку продолжения. Прямой запуск `Halcyon Sun.exe` может снова вызвать ошибку `default.flo`.

> Нужна установленная игра, доступ на запись в её папку и .NET Framework 4.5 или новее. Python и командная строка для установки не нужны. Утилита не подписана цифровой подписью. Контрольные суммы доступны в [SHA256SUMS.txt](https://github.com/EstySD/HalcyonSunFix/releases/latest/download/SHA256SUMS.txt).

## Какой файл выбрать

| Файл | Когда пригодится |
| --- | --- |
| [HalcyonSunFix-Offline.exe](https://github.com/EstySD/HalcyonSunFix/releases/latest/download/HalcyonSunFix-Offline.exe) | Рекомендуется. Работает без сети после скачивания. |
| [HalcyonSunFix.exe](https://github.com/EstySD/HalcyonSunFix/releases/latest/download/HalcyonSunFix.exe) | Маленький установщик (18 КиБ). Загружает 9 МБ с GitHub автора dgVoodoo, при сбое пробует резервную копию в нашем релизе. |
| dgVoodoo2_87_8.zip | Резервный оригинальный архив для онлайн-установщика. Распаковывать в игру не нужно. |

## Если что-то пошло не так

- **«Неподдерживаемая версия».** Утилита проверяет SHA-256 обоих EXE. Поддерживается одна русская сборка. Если вы уже заменяли лаунчер, верните свой оригинал.
- **В папке уже есть DDraw.dll, D3DImm.dll или HS.** Сохраните прежний фикс в отдельном месте и повторите установку. Не перемещайте HS, если программа уже показывает «Исправление установлено».
- **Ошибка графики.** Проверенный режим в настройках лаунчера — первый аппаратный драйвер (`JR_Video_Driver_Id 1`), 800×600, 16 бит. Утилита сама настройки игры не меняет.
- **Нужно удалить фикс.** Закройте игру и лаунчер. Снова откройте утилиту, выберите тот же HSLauncher.exe и нажмите **Удалить исправление**. Пока фикс установлен, храните папку HS вместе с игрой. В ней лежит оригинал лаунчера.

В [Issues](https://github.com/EstySD/HalcyonSunFix/issues) укажите издание игры, версию Windows, видеокарту, текст ошибки и на каком шаге она возникла. Не прикладывайте игровые файлы.

## Как это работает

MProfile.exe проверяет видеокарту через системный DirectDraw. Если сторонняя DDraw.dll лежит в корне игры, проверка может помешать запуску лаунчера. Утилита разделяет эти два процесса.

- В HS создаются неизменённая копия игры Game.exe, резервная копия HSLauncher.original, библиотеки x86 DDraw.dll и D3DImm.dll и локальный файл настроек dgVoodoo.
- В HSLauncher.exe три ссылки на имя игры заменяются на `HS\Game.exe`. Путь без пробела позволяет игре принять параметры сценария. Результат проверяется по SHA-256.
- Исходный Halcyon Sun.exe, сценарии, сохранения и системные библиотеки остаются без изменений. Подмена default.flo не требуется.

Проверены запуск через лаунчер, первая боевая миссия и стрельба. Прохождение всех 12 эпизодов не проверялось.

## Сборка и тестирование

На Windows запустите `build.cmd` с установленным компилятором .NET Framework 4.x. Для сборки обоих вариантов положите рядом с ним оригинальный [dgVoodoo2_87_8.zip](https://github.com/dege-diosg/dgVoodoo2/releases/download/v2.87.8/dgVoodoo2_87_8.zip). Без архива собирается только онлайн-версия.

Для тестов укажите папку с собственными оригинальными HSLauncher.exe и Halcyon Sun.exe. Проверки работают на временных копиях.

```powershell
powershell -NoProfile -File .\Test-Fix.ps1 -GameFolder "D:\Games\HalcyonSun"
powershell -NoProfile -File .\Test-Fix.ps1 -GameFolder "D:\Games\HalcyonSun" -Installer .\HalcyonSunFix.exe
```

## English

**Halcyon Sun (2002) Windows compatibility fix for the Russian 2004 Noviy Disk edition only.** Targets DirectDraw crashes at 0x0043107B, HSLauncher startup failures and the “cannot open default.flo” error. Other builds, including the English edition, are rejected by hash.

[Download the offline installer](https://github.com/EstySD/HalcyonSunFix/releases/latest/download/HalcyonSunFix-Offline.exe). Close the game, select HSLauncher.exe using **Обзор** (Browse), then choose **Установить исправление** (Install). Always start the game through HSLauncher.exe. Reopen the utility and choose **Удалить исправление** to restore the original launcher.

## Благодарности и права

Спасибо Dege за [dgVoodoo2](https://github.com/dege-diosg/dgVoodoo2). Оригинальный архив версии 2.87.8 распространяется без изменений согласно [условиям автора](https://dgvoodoo2.dege.freeweb.hu/dgVoodoo2/ReadmeGeneral_page/). Неофициальный проект, не связанный с издателем. Игра и её исполняемые файлы в релиз не входят. Используйте утилиту только при наличии соответствующих прав.
