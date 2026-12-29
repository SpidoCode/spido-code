# Antigravity — Contexto y Definiciones de SpidoCode

> Documento vivo de contexto, arquitectura y decisiones de diseño para el desarrollo y pulido de **SpidoCode** (`rover-edu-code`).

---

## 1. Visión del Juego
- **Género:** Juego educativo de programación y automatización en Godot 4 / GDScript (3D sobre grilla).
- **Inspiración:** *The Farmer Was Replaced* y *CodeMarket*.
- **Bucle principal:**
  1. El jugador programa al robot **Spid** en una variante educativa de **Python** (lenguaje Spid).
  2. Spid navega el asteroide, detecta y mina minerales que aparecen en las casillas y los transfiere a la nave.
  3. Con los minerales acumulados en la nave, el jugador compra mejoras en la **Tienda (Centro de Mejoras)**: hardware (velocidad, taladro, capacidad de tolva), expansión del terreno, tipos de minerales/sensores y nuevas capacidades de sintaxis.
  4. Las nuevas mecánicas y tamaños de sector generan una **necesidad real** de escribir algoritmos más inteligentes y optimizados.

---

## 2. Arquitectura Clave (Archivos Principales)
- **Intérprete y compilador Spid:** `script/services/code_executor.gd`
- **Validador de sintaxis desbloqueada:** `script/services/gestor_sintaxis.gd`
- **Lexer (en desuso actual):** `script/lexer.gd`
- **Robot y sensores:** `script/spid.gd`
- **Mundo, grilla y spawn de minerales:** `script/mundo.gd`
- **Interfaz, tienda, precios y evaluación de condiciones:** `script/interfaz.gd`
- **Layout visual del árbol de mejoras:** `script/tienda_layout.gd`
- **Misiones y progresión:** `script/services/mission_service.gd`
- **Persistencia local / Supabase:** `script/services/progress_service.gd`, `script/services/supabase.gd`
- **Tests headless:** `tests/test_*.gd`

---

## 3. Reglas de Proyecto y Compatibilidad
- **Motor:** Godot 4 / GDScript.
- **No romper:** `Auth`, `MissionService`, `ProgressService`, restauración de campaña ni los tests existentes en `tests/`.
- **Seguridad / Web:** No transmitir tokens ni contraseñas en URLs; no tocar Supabase remoto ni crear usuarios sin autorización.
- **Estilo:** Mantener la identidad Python-like en Spid (indentación con `:`, `and`/`or`/`not`, listas `[...]`, `def`).

---

## 4. Roadmap Acordado (Fases de Pulido)

### Fase A — Completar el Lenguaje Spid (`code_executor.gd`) — *COMPLETADA*
Objetivo cumplido: Spid ahora soporta un conjunto completo de expresiones, condiciones y control de flujo Python-like:
1. **Evaluador de expresiones unificado** (`_evaluar_expresion` / `_es_expresion_valida`):
   - Precedencia real (`*`, `//`, `%` antes que `+`, `-`), paréntesis `( ... )` y números negativos.
   - `len(lista)` y acceso por índice `lista[i]` (incluyendo índices negativos como `lista[-1]`).
   - Telemetría y sensores: `spid.tamano_mundo()`, `spid.minerales_en_nave()`, `spid.minerales_en_spid()`, `spid.hay_mineral()`, `spid.tiene_espacio()`, `spid.en_base()`.
2. **Evaluador de condiciones unificado** (`_validar_condicion` / `_evaluar_condicion_booleana` para `if`, `elif` y `while`):
   - Operadores lógicos: `and` (`&&`, `&`), `or` (`||`, `|`), `not`, con cortocircuito y paréntesis.
   - Comparaciones generales: `==`, `!=`, `<`, `<=`, `>`, `>=` entre cualquier par de expresiones.
3. **Estructuras de control y variables completas:**
   - `elif <condicion>:` encadenado en `if / elif / else` a cualquier nivel de anidamiento (`_compilar_bloque` / `_ejecutar_bloque`).
   - Asignaciones compuestas: `+=`, `-=`, `*=`, `//=`, `%=`.
   - Listas dinámicas: `lista.append(expr)`, `lista.pop([idx])` y `lista[idx] = expr`.
   - `range(fin)`, `range(inicio, fin)` y `range(inicio, fin, paso)`.
   - Control de flujo: `break`, `continue` en bucles y `return [expr]` en funciones `def`.
   - `spid.mover()` soporta expresiones como `spid.mover(ruta[0])`.

### Fase B — Sistema de Minerales, Diamantes y Estrategia (`mundo.gd` + `spid.gd`) — *EN PROGRESO*
- **Implementado:** 3 tipos de minerales con el mismo mesh/escena diferenciados por color y valor:
  - Verde: valor `1`
  - Morado: valor `3`
  - Azul: valor `5`
- **Implementado:** Sensor `spid.valor_mineral()` (devuelve `0`, `1`, `3` o `5`) utilizable en expresiones y condiciones de Spid.
- **Pendiente:** Sistema de respawn por tiempo/veta, coordenadas `spid.pos_x()` / `spid.pos_y()` y auditoría/rebalanceo de misiones para campaña de ~12 horas.

### Fase C — Tienda, Balance Económico y Necesidad Real (`interfaz.gd` + `tienda_layout.gd`) — *PENDIENTE*
- Reestructurar en 3 ramas: **Hardware** (velocidad, taladro, capacidad de tolva, valor), **Terreno/Vetas** y **Sintaxis/Sensores**.
- Escalar costos y capacidades para que cada mejora de lenguaje responda a un cuello de botella real del juego.

---

## 5. Registro de Decisiones y Cambios
- **2026-12-26:** Se decide mantener **Python-like (Spid)** en lugar de migrar a Java. Se crea `antigravity.md` como documento de contexto.
- **2026-12-26:** **Fase A completada** en `script/services/code_executor.gd` y validada con `tests/test_lenguaje_spid_completo.gd`.
- **2026-12-26:** Integrada la progresión de las nuevas sintaxis en `script/services/gestor_sintaxis.gd`, `script/tienda_layout.gd` y `script/interfaz.gd` (sin alterar el esquema de guardado en `ProgressService` ni `MissionService`):
  - **Fase 2 (Sector 2×3):** `if`, `elif`, `else` y operadores lógicos (`and`, `or`, `&`, `|`)
  - **Fase 3 (Ciclo For):** `for` e `in range(...)`
  - **Fase 5 (Telemetría):** `spid.tamano_mundo()`, `break` y `continue`
  - **Fase 6 (Sector 4×3):** listas `[...]`, `len()`, `.append()`, `.pop()`, indexación y `spid.mover()`
  - **Fase 7 (Sector 4×4):** `def` y `return`
- **2026-12-26:** Rediseñada la tienda en `script/tienda_layout.gd` e integrada en `script/interfaz.gd` con estética estilo CodeMarket en **3 pestañas** (`Terreno`, `Hardware`, `Código`), árbol conectado de nodos por texto y panel inferior de descripción + botón de compra.
- **2026-12-26:** **Fase B/C en progreso** (`spid.gd`, `code_executor.gd`, `interfaz.gd`, `tienda_layout.gd`):
  - Añadidos sensores `spid.pos_x()` y `spid.pos_y()`. (`MAX_WHILE_ITER` se mantiene en `50` por compatibilidad con `test_parametros_variables.gd`).
  - Implementadas 5 mejoras de **Hardware por niveles (0→5)** en la pestaña `Hardware` y persistencia en `hardware_upgrades`: Taladro (`drill_speed`), Motores (`move_speed`), Tolva (`spid_capacity`), Bodega Nave (`ship_capacity`) y Refinador (`refinery_mult`).
- **2026-12-29:** Actualizado `script/archivo_ada.gd` con toda la sintaxis nueva (`elif`, `and`/`or`/`not`, `+=`, `break`/`continue`, `return`, `lista`, `spid.valor_mineral()`, `spid.pos_x()`, `spid.pos_y()`). Añadidos sectores grandes **6×6** y **8×8** en `mundo.gd`, `spid.gd`, `interfaz.gd` y `tienda_layout.gd`.
- **2026-12-29 (Economía 3 colores + Códice activo):**
  - **Recursos por color (`verde`, `morado`, `azul`):** `tolva_colores` y `nave_colores` en `interfaz.gd` con persistencia `minerals_by_color` (compatible con partidas previas). `PRECIOS_COLOR` y `costos_colores` en `HARDWARE_CONFIG` escalan progresivamente de solo verdes a costos combinados de los 3 colores.
  - **Sensores de color en Spid:** `spid.tipo_mineral()`, `spid.verdes_en_nave()`, `spid.morados_en_nave()`, `spid.azules_en_nave()` expuestos en `spid.gd` y `code_executor.gd`.
  - **Códice útil (`ArchivoADA`):** Agregadas fichas `telemetria` y `protocolo_maestro`, botón `COPIAR EJEMPLO` en `archivo_ada.gd`, `abrir_concepto(id_clave)`, botón `"Ver en Códice"` en `tienda_layout.gd` y apertura automática la primera vez que se compra una mejora de código.
  - Próximo paso sugerido: contratos de producción largos en `mission_service.gd` y corregir los fallos previos de `test_restauracion_campana.gd`.
