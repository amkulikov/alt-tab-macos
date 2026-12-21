# Personal Offline Build of AltTab

Сборка из официального исходного кода `lwouis/alt-tab-macos` (GPL-3.0) без телеметрии, AppCenter, Sparkle-автообновлений и проверок лицензии. Собирается в GitHub Actions и публикуется в GitHub Releases этого репозитория.

## Установка / обновление на любом Mac (ванлайнер)

Ни Xcode, ни `gh`, ни Homebrew не нужны — достаточно выполнить в терминале:

```bash
curl -fsSL https://raw.githubusercontent.com/amkulikov/alt-tab-macos/personal/scripts/install_personal.sh | bash
```

### Что делает скрипт
1. Скачивает последний собранный `AltTab.zip` из GitHub Releases (`releases/latest/download/AltTab.zip`).
2. Если в твоей Связке ключей (`login.keychain-db`) ещё нет локального сертификата **`Personal macOS Local`**, создаёт самоподписанный сертификат на 10 лет и добавляет доверие для `codeSign` *(при первой установке на новом Mac система один раз запросит Touch ID / пароль)*. Временные файлы ключа удаляются автоматически.
3. Переподписывает `AltTab.app` и вложенные фреймворки сертификатом `Personal macOS Local` (чтобы macOS не сбрасывала права Accessibility при последующих обновлениях).
4. Останавливает текущий AltTab, ставит свежий в `/Applications/AltTab.app`, снимает карантин и запускает приложение.

### После первой установки на новом Mac
Выдай AltTab разрешение в **Системные настройки → Конфиденциальность и безопасность → Универсальный доступ (Accessibility)**.  
*(Если AltTab уже стоял с официальной подписью — удали старую запись кнопкой `−` и добавь `/Applications/AltTab.app` заново. Screen Recording нужен только для миниатюр/превью окон.)*

---

## Обновление ветки `personal` с апстрима

```bash
git fetch upstream
git rebase upstream/master
git push --force-with-lease origin personal
```

После пуша GitHub Actions автоматически соберёт новый релиз и обновит `releases/latest/download/AltTab.zip`. На всех Mac достаточно снова запустить ванлайнер выше.
