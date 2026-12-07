# Créditos / Acknowledgements

Esta skill reúne en un solo script de PowerShell las mejores ideas de la comunidad que conecta Claude Code con Antigravity CLI (`agy`). Se revisaron 24 proyectos en diciembre de 2026. **No se copió código**: cada idea se reimplementó desde cero y se probó en agy 1.5.25 / Windows 11. Gracias a sus autores.

This skill combines the community's best ideas for connecting Claude Code to the Antigravity CLI (`agy`) into a single PowerShell script. 24 projects were reviewed in December 2026. **No code was copied**: every idea was reimplemented from scratch and tested on agy 1.5.25 / Windows 11.

| Proyecto | Licencia | Idea que tomamos |
|---|---|---|
| [yuting0624/antigravity-for-claude-code](https://github.com/yuting0624/antigravity-for-claude-code) | MIT | No confiar en el "verde" del modelo; escalera de modelos con fallback; medición de que reanudar cuesta más tokens |
| [markfulton/claude-antigravity-agents](https://github.com/markfulton/claude-antigravity-agents) | MIT | Cerrar stdin (agy se cuelga con stdin abierto) |
| [MehmetCil04/agy-delegate](https://github.com/MehmetCil04/agy-delegate) | MIT | Informe JSON forzado con `--json-schema`; comparar archivos reportados con cambios reales; `deny write_file(*)` para solo lectura |
| [FaustoSoftware/claude-with-agy](https://github.com/FaustoSoftware/claude-with-agy) | MIT | Enfoque Windows; listar los comandos permitidos en el prompt; checklist de auditoría (tests relajados) |
| [liangle902/agy-delegate](https://github.com/liangle902/agy-delegate) | Apache-2.0 | Cuota sin gastar tokens; salida de una línea + todo a archivos; texto anti-bucle (3 fallos iguales) |
| [csalhuaa/agy-delegate](https://github.com/csalhuaa/agy-delegate) | MIT | `deny read_file` de carpetas de credenciales; routing por tipo de tarea; estadísticas por modelo; kill de árbol |
| [SinanTufekci/antigravity-intern](https://github.com/SinanTufekci/antigravity-intern) | MIT | `--disable-slash-commands`; reanudar "sin herramientas" para recuperar la respuesta |
| [delphium226/agy-delegate](https://github.com/delphium226/agy-delegate) | MIT | `--context`: pre-capturar comandos a archivos + `--add-dir`; prompts largos por archivo |
| [nawatw/claude-agy-delegate](https://github.com/nawatw/claude-agy-delegate) | MIT | Timeout de 9 min para caber en el límite de Claude; conversación por carpeta (nunca `agy -c`) |
| [matex-xyz/antigravity-delegate](https://github.com/matex-xyz/antigravity-delegate) | MIT | "Entrada grande, salida pequeña"; truncar y guardar la respuesta completa |
| [Cchheanglim/teamwork-dreamwork](https://github.com/Cchheanglim/teamwork-dreamwork) | MIT | Reglas `command(...)` exactas vía `--settings`; ver reglas activas con `/permissions` |
| [unlikelyzero/agy-companion](https://github.com/unlikelyzero/agy-companion) | Apache-2.0 | Validar el modelo contra `agy models` antes de gastar |
| [andreilungeanu/agy-delegate-mcp](https://github.com/andreilungeanu/agy-delegate-mcp) | MIT | "Consejo": el mismo brief a varios modelos |
| [letya999/antigravity-delegate](https://github.com/letya999/antigravity-delegate) | MIT | Contrato de códigos de salida |
| [WenyuChiou/antigravity-delegate](https://github.com/WenyuChiou/antigravity-delegate) | MIT | Clasificar errores de auth/cuota solo en ejecuciones fallidas |
| [x51xxx/antigravity-mcp-server](https://github.com/x51xxx/antigravity-mcp-server) | MIT | "Una llamada bloqueada descarta toda la respuesta" (lo confirmamos) |
| [GerardoFC8/agy-claude](https://github.com/GerardoFC8/agy-claude) | MIT | Formato del JSON de `/usage` |

Proyectos sin licencia de los que solo se tomaron ideas generales, sin código: davdittrich/delegate-agy (review con otra familia de modelos), jacob-bd/antigravity-cli-skill (recetas de `--settings`), kime541200/agy-delegate (cuándo delegar), hah23255/agy-delegate (worktree por tarea).

También revisados: SafeMantella/claude-code-agy-CLI-skill, future-agi/agy-claude-plugin, byrnehollander/agy-delegates.
