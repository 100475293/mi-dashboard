# Mi dashboard

Dashboard personal: tareas, dinero (con categorías), inversiones, deporte, objetivos por año, calendario y secciones.

- **Web:** GitHub Pages (este repositorio). Solo hay código; tus datos no están aquí.
- **Datos:** Supabase, protegidos con tu usuario y contraseña.
- **Precios:** cada día laborable por la noche, `.github/workflows/precios.yml` actualiza el valor de las inversiones que tienen símbolo de Yahoo Finance. Todo es gratis.

## Entrar
Solo tú tienes cuenta. Entras una vez en cada dispositivo y se queda guardado.

## Instalarla como app
- **iPhone / iPad:** abre la web en Safari → Compartir → *Añadir a pantalla de inicio*.
- **Ordenador:** en Chrome o Edge, icono de instalar en la barra de direcciones. En Safari (Mac): Archivo → *Añadir al Dock*.

## Apuntar pagos de Apple Pay (iPhone)
1. En el dashboard: Ajustes → **Apple Pay y Siri**. Ahí tienes la URL, la *apikey* y tu clave, con botón de copiar.
2. App **Atajos** → Automatización → **+** → **Transacción** → elige tus tarjetas → *Ejecutar inmediatamente*.
3. (Opcional) Acción **Pedir entrada** (texto): «Comercio: *Comercio* · Importe: *Importe*. ¿Cómo lo llamo?», respuesta por defecto *Comercio*.
4. Acción **Obtener contenido de URL**:
   - URL: la de Ajustes. Método: **POST**.
   - Cabeceras: `apikey` = la clave de Ajustes.
   - Cuerpo: JSON con `t` = tu clave, `comercio` = variable *Comercio*, `importe` = variable *Importe* y, si usas el paso 3, `nombre` = *Entrada proporcionada*.
5. Listo: cada pago con Apple Pay aparece en Dinero con su categoría sugerida.
6. (Opcional) Acción **Mostrar notificación** con *Contenido de la URL*: te confirma «Apuntado: … · … €».

## Dictar gastos
- **En la web:** en Dinero, botón **Dictar** de la tarjeta «Apuntar en…». Di concepto y cantidad, varios seguidos: «pantalones 50, cervezas con Alfredo 30, nómina 900». Si el micro no va, usa el del teclado en la misma ventana. Antes de guardar te enseña la lista para corregirla. Para ingresos o inversiones, empieza por esa palabra: «ingreso nómina 881 euros».
- **Con Siri (iPhone):** Atajos → **+** → nuevo atajo llamado *Apunta un gasto*:
  1. Acción **Dictar texto** (idioma: español).
  2. Acción **Obtener contenido de URL**: la URL de Siri de Ajustes → *Apple Pay y Siri*, método **POST**, mismas cabeceras que Apple Pay, cuerpo JSON con `t` = tu clave y `texto` = *Texto dictado*.
  3. Acción **Mostrar resultado** (Siri te leerá lo que ha apuntado).
  Luego: «Oye Siri, apunta un gasto».

## Archivos
- `index.html` — la web. `config.js` — conexión con Supabase (clave pública).
- `supabase/schema.sql` — tablas, permisos y las funciones de Apple Pay y Siri.
- `scripts/precios.mjs` — actualización de precios.
