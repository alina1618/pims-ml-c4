workspace "PIMS-ML" "Модель C4 інформаційної системи прогнозного управління запасами інтернет-магазину (ЛР № 8)" {

    !impliedRelationships false

    model {
        // Особи - основні актори ЛР № 6 (ролі таблиці Користувач, ЛР № 4)
        owner = person "Власник" "Аналізує неліквідні запаси й заморожений капітал"
        buyer = person "Менеджер із закупівель" "Веде довідники, розглядає й підтверджує чернетки замовлень"
        sales = person "Менеджер з продажу" "Реєструє продажі"
        keeper = person "Комірник" "Реєструє надходження, списання й брак"
        itSupport = person "ІТ-підтримка" "Імпортує історію продажів із файлів CSV"

        // Зовнішні системи - другорядні актори ЛР № 6
        weather = softwareSystem "Сервіс погоди" "Надає прогноз температури й опадів на 14 днів" "External"
        feed = softwareSystem "Фід постачальника" "Надає ознаку наявності товару в постачальника" "External"
        messenger = softwareSystem "Месенджер" "Доставляє сповіщення менеджеру" "External"

        pims = softwareSystem "PIMS-ML" "Облік запасів, нічний ML-прогноз попиту, чернетки замовлень постачальникам, аналіз неліквідів" {
            web = container "Вебзастосунок" "Інтерфейс і рольові дашборди для всіх користувачів на ПК і планшетах" "TypeScript, Vue.js 3 (адаптивний SPA)" "Browser"
            api = container "Сервер застосунку" "Логіка прецедентів, автентифікація й ролі, інтеграція з фідами й месенджером" "Python 3.12, Django REST Framework" {
                group "Шар представлення" {
                    authC = component "Автентифікація та ролі" "Перевіряє сеанс і роль користувача (UC-01, QR-04, CON-01)" "Django auth, DRF permissions"
                    ordersApi = component "API чернеток замовлень" "Відкриття, редагування, підтвердження й відхилення чернеток (UC-12, UC-13, UC-14)" "DRF ViewSet"
                    stockApi = component "API обліку й аналітики" "Довідники, продажі, імпорт CSV, рух товару, неліквіди (UC-02 - UC-06, UC-15)" "DRF ViewSet"
                    jobApi = component "Обробник розкладу" "Внутрішня точка запуску нічного формування чернеток (UC-09)" "DRF APIView"
                }
                group "Шар застосунку" {
                    replMgr = component "Керування поповненням" "Сценарій формування чернеток: ризик, обсяг, групування, сповіщення (UC-09)" "Python-модуль"
                    availSvc = component "Сервіс наявності" "Перевіряє наявність SKU у фіді постачальника (UC-10)" "Python-модуль"
                    orderMgr = component "Керування замовленнями" "Сценарії розгляду чернетки й зміни статусу (UC-12 - UC-14)" "Python-модуль"
                    stockSvc = component "Сервіси обліку й аналітики" "Облік продажів і руху, імпорт, пошук неліквідів (UC-02 - UC-06, UC-15)" "Python-модуль"
                }
                group "Шар домену" {
                    domain = component "Доменна модель" "SKU, Залишок, Замовлення, Прогноз та інші класи з правилами ROP, MOQ і статусів" "Python-класи"
                }
                group "Шар інфраструктури" {
                    repos = component "Репозиторії MySQL" "Реалізують ІРепозиторійПрогнозів, ІРепозиторійЗапасів, ІРепозиторійЗамовлень (Repository)" "Django ORM"
                    auditRepo = component "Журнал аудиту" "Реалізує ІЖурналАудиту: лише додає записи (QR-05)" "Django ORM"
                    feedAdapter = component "Адаптер фіду" "Реалізує ІФідПостачальника; тайм-аут і значення «не перевірено» при збої (Adapter)" "Python, httpx"
                    msgAdapter = component "Адаптер месенджера" "Реалізує ІСповіщення; до трьох спроб надсилання (Adapter)" "Python, httpx"
                }
            }
            forecast = container "Сервіс нічного прогнозування" "Щоночі прогнозує попит для кожного SKU з погодною корекцією" "Python 3.12, pandas, scikit-learn (пакетний процес)"
            db = container "База даних pims_ml" "13 таблиць ЛР № 4: каталог, залишки, продажі, рух, прогнози, замовлення, журнал аудиту" "MySQL 8.0" "Database"
        }

        // Рівень 1 - системний контекст (без технологій)
        owner -> pims "Переглядає неліквіди й рекомендації знижок"
        buyer -> pims "Розглядає чернетки замовлень, веде довідники й статуси"
        sales -> pims "Реєструє продажі"
        keeper -> pims "Реєструє надходження, списання й брак"
        itSupport -> pims "Імпортує історію продажів"
        pims -> weather "Отримує прогноз погоди"
        pims -> feed "Перевіряє наявність товарів"
        pims -> messenger "Надсилає сповіщення про нові чернетки"
        messenger -> buyer "Доставляє сповіщення"

        // Рівень 2 - контейнери
        owner -> web "Переглядає дашборд неліквідів" "HTTPS"
        buyer -> web "Працює з чернетками й довідниками" "HTTPS"
        sales -> web "Вносить продажі" "HTTPS"
        keeper -> web "Реєструє рух товару" "HTTPS"
        itSupport -> web "Завантажує файли CSV" "HTTPS"
        web -> api "Викликає REST API із сесійним токеном" "JSON/HTTPS"
        api -> db "Читає й записує дані" "SQL/TCP"
        api -> feed "Запитує наявність товарів" "JSON/HTTPS"
        api -> messenger "Надсилає сповіщення" "JSON/HTTPS" "Async"
        forecast -> db "Читає історію продажів, записує запуск і прогнози" "SQL/TCP"
        forecast -> weather "Отримує прогноз погоди на 14 днів" "JSON/HTTPS"
        forecast -> api "Ініціює формування чернеток після успішного прогнозу" "JSON/HTTPS"

        // Рівень 3 - компоненти Сервера застосунку
        web -> authC "Надсилає запити із сесійним токеном" "JSON/HTTPS"
        forecast -> jobApi "Ініціює формування чернеток" "JSON/HTTPS"
        authC -> ordersApi "Передає запит менеджера із закупівель"
        authC -> stockApi "Передає запит відповідно до ролі"
        jobApi -> replMgr "Запускає формування чернеток на дату"
        ordersApi -> orderMgr "Викликає сценарій розгляду чернетки"
        stockApi -> stockSvc "Викликає сценарії обліку й аналітики"
        replMgr -> availSvc "Перевіряє наявність SKU з ризиком"
        replMgr -> domain "Оцінює ризик і обсяг, створює чернетки"
        orderMgr -> domain "Підтверджує, відхиляє, редагує замовлення"
        stockSvc -> domain "Змінює залишки, оцінює неліквід"
        replMgr -> repos "Читає прогнози, SKU, «в дорозі»; зберігає чернетки"
        orderMgr -> repos "Читає й зберігає замовлення"
        stockSvc -> repos "Читає й записує облікові дані"
        orderMgr -> auditRepo "Реєструє дії з чернетками"
        availSvc -> feedAdapter "Запитує наявність через ІФідПостачальника"
        replMgr -> msgAdapter "Передає сповіщення через ІСповіщення" "" "Async"
        repos -> db "Читає й записує дані" "SQL/TCP"
        auditRepo -> db "Додає записи журналу" "SQL/TCP"
        feedAdapter -> feed "Запитує наявність" "JSON/HTTPS"
        msgAdapter -> messenger "Надсилає повідомлення" "JSON/HTTPS" "Async"

        // Розгортання
        prod = deploymentEnvironment "Production" {
            deploymentNode "Пристрій користувача" "" "ПК, планшет або смартфон; сучасний браузер" {
                webInst = containerInstance web
            }
            deploymentNode "Хмарний віртуальний сервер" "" "Ubuntu Server 24.04 LTS, 4 vCPU, 8 ГБ RAM" {
                deploymentNode "Docker Engine" "" "Docker Engine, Docker Compose" {
                    proxy = infrastructureNode "Зворотний проксі" "TLS, роздача статичних файлів SPA, маршрутизація /api" "Caddy 2"
                    scheduler = infrastructureNode "Планувальник" "Запускає нічне прогнозування о 01:00" "cron"
                    apiInst = containerInstance api
                    forecastInst = containerInstance forecast
                }
            }
            deploymentNode "Керована база даних" "" "Сервіс MySQL хмарного провайдера, щоденні резервні копії" {
                dbInst = containerInstance db
            }
        }
        webInst -> proxy "Завантажує SPA й надсилає запити до API" "HTTPS, порт 443"
        proxy -> apiInst "Передає запити до API" "HTTP, порт 8000"
        scheduler -> forecastInst "Запускає пакетний процес" "docker compose run"
    }

    views {
        systemContext pims "Context" "Діаграма системного контексту PIMS-ML" {
            include *
            autoLayout lr
        }

        container pims "Containers" "Діаграма контейнерів PIMS-ML" {
            include *
            // зв'язок показано на діаграмі контексту
            exclude relationship==messenger->buyer
            autoLayout lr
        }

        component api "Components" "Діаграма компонентів контейнера Сервер застосунку" {
            include *
            autoLayout tb
        }

        dynamic pims "UC09" "Динамічна діаграма UC-09 «Сформувати чернетки замовлень»" {
            forecast -> db "Записує прогноз і позначає запуск успішним"
            forecast -> api "Ініціює формування чернеток на дату"
            api -> db "Читає останній успішний запуск, прогнози, активні SKU і кількість «в дорозі»"
            api -> feed "Запитує наявність SKU з ризиком дефіциту"
            api -> db "Зберігає чернетки замовлень і позиції зі статусом «чернетка»"
            api -> messenger "Надсилає сповіщення про нові чернетки"
            messenger -> buyer "Доставляє сповіщення менеджеру"
            autoLayout lr
        }

        deployment pims prod "Deployment" "Діаграма розгортання, середовище Production" {
            include *
            // запити від браузера проходять через зворотний проксі
            exclude relationship==webInst->apiInst
            autoLayout lr
        }

        styles {
            element "Element" {
                color #ffffff
            }
            element "Person" {
                shape Person
                background #08427b
            }
            element "Software System" {
                background #1168bd
            }
            element "External" {
                background #8b8b8b
            }
            element "Container" {
                background #438dd5
            }
            element "Browser" {
                shape WebBrowser
            }
            element "Database" {
                shape Cylinder
            }
            element "Component" {
                background #85bbf0
                color #000000
            }
            element "Deployment Node" {
                background #ffffff
                color #000000
            }
            element "Infrastructure Node" {
                background #e5e5e5
                color #000000
            }
            relationship "Relationship" {
                style dashed
            }
            relationship "Async" {
                style dotted
            }
        }
    }
}
