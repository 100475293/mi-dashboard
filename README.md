# Mi dashboard

Dashboard personal: tareas, dinero (con categorías), inversiones, deporte, objetivos por año, calendario y secciones.

- **Web:** GitHub Pages (este repositorio). Solo hay código; tus datos no están aquí.
- **Datos:** Supabase, protegidos con tu usuario y contraseña.
- **Precios:** cada día laborable por la noche, `.github/workflows/precios.yml` actualiza el valor de las inversiones que tienen símbolo de Yahoo Finance. Todo es gratis.

## Instalarla como app
- **iPhone / iPad:** abre la web en Safari → Compartir → *Añadir a pantalla de inicio*.
- **Ordenador:** en Chrome o Edge, icono de instalar en la barra de direcciones. En Safari (Mac): Archivo → *Añadir al Dock*.

## Apuntar pagos de Apple Pay (iPhone)
1. En el dashboard: Ajustes → **Apple Pay**. Ahí tienes la URL, la *apikey* y tu clave, con botón de copiar.
2. App **Atajos** → Automatización → **+** → **Transacción** → elige tus tarjetas → *Ejecutar inmediatamente*.
3. (Opcional) Acción **Pedir confirmación**: «¿Apuntar *Importe* en *Comercio*?».
4. Acción **Obtener contenido de URL**:
   - URL: la de Ajustes. Método: **POST**.
   - Cabeceras: `apikey` = la clave de Ajustes; `Content-Type` = `application/json`.
   - Cuerpo: JSON con `t` = tu clave, `comercio` = variable *Comercio*, `importe` = variable *Importe*.
5. Listo: cada pago con Apple Pay aparece en Dinero con su categoría sugerida.

## Archivos
- `index.html` — la web. `config.js` — conexión con Supabase (clave pública).
- `supabase/schema.sql` — tablas, permisos y la función de Apple Pay.
- `scripts/precios.mjs` — actualización de precios.
