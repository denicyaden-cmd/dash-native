# Дашборд — iOS-приложение (нативное, SwiftUI)

Нативный клиент дашборда `dash.cherfam.ru`: главный экран, дела, виджеты сервера/VPS/погоды,
профиль и настройки. Вход — через `core/mobile.php` (JSON), данные — `core/api.php`.

Дизайн повторяет PWA дашборда: glass-карточки, светлая и тёмная темы, нижняя навигация
«Главная · График · Профиль».

## Сборка

Проект генерируется XcodeGen и собирается в GitHub Actions (macOS):

```bash
xcodegen generate
xcodebuild -project Dash.xcodeproj -target Dash -configuration Release -sdk iphoneos \
  SYMROOT="$PWD/build" OBJROOT="$PWD/build/obj" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build
```

Готовый `.ipa` ставится через sideloop (бесплатный Apple ID, подпись 7 дней).

## Статус

Версия 2.1 — иконка бренда v2; вход с Face ID и кодом доступа (1703, если Face ID не прошёл), главный экран (доход, смена, дела, часы, виджеты), График смен,
Доходы, Подписки, Кредиты, Заметки, Буфер обмена, Покупки, Машина, Коммуналка, План операций,
Истории, Поиск, Загрузка файлов. МИС, CHDVPM и ИИ-ассистент в приложении не нужны
(решение владельца 05.12.2026) и в сетке инструментов скрыты.

Разработчик: ChDV · © ChDV
