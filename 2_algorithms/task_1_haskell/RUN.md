# Запуск

GHC с пакетами `directory` и `filepath` из стандартной поставки.

```bash
runghc Main.hs sample/left sample/right
runghc Main.hs sample/left sample/left
```

Первый запуск выводит `First difference: docs/b.txt`, второй `Structures are equal`. Содержимое `docs/a.txt` различается, но программа его не читает. Символьные ссылки сравниваются как отдельный тип, без перехода по ним.

На видео: объяснить рекурсивный обход отсортированных списков имён, остановку на первом различии и сравнение типов.
