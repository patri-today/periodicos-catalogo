# Catálogo de Periódicos del mundo

`catalog.json` es la lista de periódicos que descarga la app al abrirse.

1. Edita `catalog.json` y sube `version` (fecha AAAAMMDD).
2. Ejecuta `python3 check_catalog.py` para detectar errores.
3. Haz commit y push: los cambios llegan a la app sin publicar una versión nueva.

- El `id` de cada periódico no se cambia ni se reutiliza; para uno nuevo, usa un
  número mayor que todos los demás. Los de `regions` no llevan `id`.
- `categoryId`: 1 General, 2 Deportes, 3 Ciencia y Tecnología, 4 Salud, 5 Economía.
- `rssUrl` es opcional; sin él, el periódico aparece pero no aporta noticias.
