# Alerta Fresca 🛒

Proyecto escolar para registrar productos y detectar cuáles están próximos a vencer. Usa reglas de Prolog, un servidor local en Python y una interfaz web con fotografías.

## Requisitos

- Python 3
- SWI-Prolog, disponible como `swipl`
- Un navegador web moderno

## Cómo iniciar

En una terminal dentro de esta carpeta, ejecuta:

```bash
python3 server.py
```

Abre en el navegador la dirección que aparece en la terminal. Para probarlo, pulsa **Agregar ejemplos**. Para detener el servidor, vuelve a la terminal y pulsa `Ctrl+C`.

El programa funciona localmente; necesita que Python y SWI-Prolog estén instalados. El inventario se guarda en `inventario.pldata`, un archivo excluido del repositorio para mantener los datos de cada usuario en su computadora.

## Archivos principales

- `vencimientos.pl`: reglas para calcular fechas, alertas y recomendaciones.
- `api.pl`: comunicación JSON entre Prolog y el servidor.
- `server.py`: servidor local de Python.
- `index.html`, `styles.css` y `app.js`: interfaz.
- `viewer3d.js` e `images/`: fotografías ilustrativas de productos.

Las fotografías tienen licencias individuales. Consulta [sus créditos](images/CREDITOS.md) antes de reutilizarlas.
