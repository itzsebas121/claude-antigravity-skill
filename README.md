# claude-antigravity-skill

**Claude orquesta, los modelos de Google Antigravity programan.**

Una skill para [Claude Code](https://code.claude.com) que delega trabajo a cualquier modelo de Google Antigravity (Gemini 4 Neon, Carbon, Hydrogen, Orchestrator, o Claude vía Antigravity) con la CLI oficial `agy`, y te devuelve un **informe corto y verificado**.

**Reúne lo mejor de 24 proyectos de la comunidad** en un solo script de PowerShell: cada idea reimplementada y probada en Windows (ver [créditos](ACKNOWLEDGEMENTS.md)).

[English version](README.en.md)

```
Tú ──► Claude Code (orquestador)
          │  escribe el brief, elige el tipo de tarea
          ▼
     agy-delegate.ps1 ── revisa cuota ── elige modelo ── permisos acotados
          │
          ▼
       agy -p ──► Gemini 4 Hydrogen / Neon / Carbon / Orchestrator
          │         edita, corre solo comandos permitidos, devuelve informe JSON
          ▼
     agy-delegate.ps1 ── compara con cambios reales ── re-ejecuta tus tests
          │
          ▼
     Claude recibe ~10 líneas: veredicto, resumen, archivos, avisos ──► te reporta
```

## Qué la hace distinta

| | |
|---|---|
| **Ahorra tokens de Claude** | El modelo devuelve un informe JSON forzado (`--json-schema`); Claude recibe unas 10 líneas en vez de la respuesta completa. `SKILL.md` corto y referencias que se leen solo si hacen falta. |
| **No confía en el "listo" del modelo** | Compara los archivos que dice haber cambiado con los cambios reales, avisa si tocó tests y re-ejecuta tu `-Verify` por su cuenta. |
| **Permisos acotados, sin `--dangerously-skip-permissions`** | Por llamada: regex de comandos permitidos sin encadenar (`; & \| $ \` < >`), `deny` de carpetas de credenciales (`.ssh`, `.aws`…), modo solo lectura real. No toca tu `settings.json`. |
| **Recupera respuestas perdidas** | En agy, un solo comando denegado vacía la respuesta entera. El script se lo evita al modelo y, si pasa igual, recupera el informe con un turno extra sin herramientas. |
| **Elige el modelo y cuida la cuota** | `-Kind quick/code/hard/refactor/review/research/plan` elige el primer modelo disponible en tu plan. Revisa la cuota antes de gastar (0 tokens) y se detiene si estás en 0 %. |
| **Windows nativo** | PowerShell 7, sin WSL ni Git Bash. Instalador que funciona desde la PowerShell 5.1 de Windows. |
| **En español** | Documentación, informe e instrucciones al modelo en español (o inglés con `-Lang en`). |

## Instalación

```powershell
git clone https://github.com/itzsebas121/claude-antigravity-skill
cd claude-antigravity-skill
powershell -NoProfile -ExecutionPolicy Bypass -File install.ps1
```

El instalador revisa e instala lo que falte (te pregunta antes):

| Requisito | Cómo |
|---|---|
| PowerShell 7 | winget (Windows pide permiso de administrador) |
| Antigravity CLI (`agy`) | [instalador oficial de Google](https://antigravity.google/docs/cli/install) (verifica SHA-512, solo tu usuario) |
| Sesión de Antigravity | abre `agy` para que inicies sesión con Google; eso lo haces tú |
| Plan de Google AI | no se puede instalar: el setup te muestra cuántos modelos tienes |
| Git | winget (opcional) |
| Claude Code | app de escritorio o CLI (`-InstallClaudeCli`) |

Opciones: `-Yes` (sin preguntar), `-SkipSetup` (solo copiar la skill), `-Project <ruta>` (solo para un proyecto). Revisar sin instalar: `setup.ps1 -Check`.

Probado con agy 1.5.25 en Windows 11.

## Uso

En una sesión nueva de Claude Code:

> Usa Antigravity para agregar validación de email al formulario de registro y verifica con `npm test`.

> Pídele a Gemini una segunda opinión sobre mi diff.

> Que Hydrogen escriba tests para `src/utils/` mientras Neon arregla el bug del carrito.

Claude escribe el brief, elige el tipo de tarea, revisa el informe y el diff, y si algo falla manda la corrección en la misma conversación (`-Continue`).

### Ejemplo de informe

```
ANTIGRAVITY · gemini-4-hydrogen-medium · code · 23s · 25034 tok · conv 65c0cf30-…
VEREDICTO: OK (exit 0)
Resumen: Created slugify.js ... and slugify.test.js with 5 test cases ...
Archivos (reales): slugify.js, slugify.test.js
Verificación del modelo: node --test: 5 tests passed, 0 failed
! AVISO: modificó archivos de tests, revisa que no haya relajado los tests
Verificación propia [node --test]: OK · ℹ tests 5 | ℹ pass 5 | ℹ fail 0
Detalle: ~/.claude/antigravity/runs/20261207-135035-124 (respuesta completa en response.md)
```

### Uso directo

```powershell
pwsh -NoProfile -File "$HOME/.claude/skills/antigravity/agy-delegate.ps1" `
  -WorkDir D:\code\mi-app -Kind code `
  -Prompt "Agrega slugify() en src/utils.js con tests" -Verify "npm test"
```

| Parámetro | Descripción |
|---|---|
| `-Prompt` / `-PromptFile` | La tarea. Los prompts de más de 20 000 caracteres van por archivo automáticamente. |
| `-WorkDir` | Carpeta del proyecto. |
| `-Kind` | `quick`, `code` (defecto), `hard`, `refactor`, `review`, `research`, `plan`. Elige el modelo. |
| `-Model` | Un id concreto de `agy models` (se valida antes de gastar). |
| `-Verify` | Tu comando de verificación; se re-ejecuta al final (exit 10 si falla). |
| `-Context "git diff"` | Ejecuta el comando y le pasa la salida al modelo como archivo. Revisiones baratas. |
| `-ReadOnly` | Prohíbe escribir archivos (automático en `review` y `research`). |
| `-Continue` | Retoma la última conversación de esa carpeta. Solo para correcciones: cuesta ~2× tokens. |
| `-AddAllow` / `-AllowCommands` | Agrega comandos permitidos / reemplaza la lista. |
| `-TimeoutMin` | 9 por defecto, para caber en el límite de 10 min de una herramienta de Claude. |
| `-Full` | Incluye la respuesta completa del modelo. |
| `-Stats` | Tasa de éxito, segundos y tokens promedio por modelo. |
| `-Lang en` | Informe e instrucciones en inglés. |
| `-SkipPermissions` | Aprueba todo. No recomendado. |

Códigos de salida: `0` OK · `1` error · `2` uso · `3` denegado · `4` autenticación · `5` sin cuota · `6` tiempo agotado · `7` el modelo reporta partial/blocked · `10` `-Verify` falló.

## Prueba de humo

```powershell
pwsh -NoProfile -File tests/smoke.ps1 -Model gemini-4-hydrogen-medium
```

Probado en agy 1.5.25 / Windows 11: tarea con tests (Hydrogen, Carbon), revisión de solo lectura con `-Context` (Neon), `-Continue`, comando no permitido (el modelo reporta BLOCKED en vez de vaciar la respuesta), `-Stats`. La recuperación tras una denegación se probó directamente con `agy`; en las pruebas del script el modelo nunca llegó a necesitarla.

## Seguridad

- El modelo edita dentro de `-WorkDir`. Trabaja en una rama de git y revisa el diff.
- Un comando permitido puede hacer mucho por sí solo (`npm run <script>` ejecuta lo que diga `package.json`). Ajusta la lista con `-AllowCommands` si la tarea toca scripts o configuración de tests.
- Tus reglas guardadas en agy pueden seguir activas; revísalas con `agy -p /permissions --output-format json`.
- Las carpetas de ejecución (`~/.claude/antigravity/runs/`) guardan tus prompts; bórralas cuando no las necesites.

## Licencia

MIT. Proyecto comunitario, sin relación con Google ni Anthropic. Ideas de la comunidad: [ACKNOWLEDGEMENTS.md](ACKNOWLEDGEMENTS.md).
