# Monoplaza 3D con el MCP de Blender

El carro de la app (`mobile/assets/models/car.glb`) y su imagen de respaldo
(`mobile/assets/images/car.png`) se crearon en Blender **a través del MCP**
[mcp-for-blender](https://github.com/ahujasid/mcp-for-blender) (antes `blender-mcp`).
El diseño es propio y ficticio. Blender solo produce los archivos: la app no lo ejecuta.

## Cómo funciona

```
Claude Code ──MCP (stdio)──▶ uvx mcp-for-blender ──socket :9876──▶ addon dentro de Blender ──▶ bpy
```

## Preparar el entorno

1. Blender 4.5 LTS.
2. Addon: descarga `addon.py` del repo del MCP, instálalo en *Edit → Preferences → Add-ons → Install from Disk* y actívalo. Arranca el servidor en el puerto 9876 (panel lateral *BlenderMCP*, tecla `N`).
3. Registra el MCP en Claude Code:
   ```sh
   claude mcp add blender -- uvx mcp-for-blender
   ```
   En una sesión nueva de Claude Code aparecen las herramientas `execute_blender_code`, `get_scene_info`, `look`, etc.

## Scripts (en orden)

Cada script es el código que se envió a la herramienta `execute_blender_code`:

| Script | Qué construye |
|---|---|
| `01_chasis.py` | materiales PBR, monocasco, morro, cubierta del motor, pontones y fondo plano |
| `02_aero_ruedas.py` | ruedas con llanta, suspensión, alerones delantero y trasero, halo y piloto |
| `03_render_export.py` | estudio con 3 luces, render de `car.png` y exportación de `car.glb` |

Para reproducirlos sin un cliente MCP en la sesión, `mcp_call.py` lanza el
mismo servidor MCP por stdio y llama a sus herramientas:

```sh
uv run --with mcp python mcp_call.py list
uv run --with mcp python mcp_call.py execute_blender_code @01_chasis.py
uv run --with mcp python mcp_call.py execute_blender_code @02_aero_ruedas.py
uv run --with mcp python mcp_call.py execute_blender_code @03_render_export.py
uv run --with mcp python mcp_call.py look '{}'    # captura del viewport
```

`car.blend` guarda la escena final para editarla a mano.

## Por qué así

- **GLB binario**: un solo archivo con mallas y materiales, que `model_viewer_plus` lee sin red; por eso funciona en modo avión.
- **Materiales Principled BSDF**: el exportador glTF los traduce a PBR (color, metálico, rugosidad), así el carro se ve igual en el teléfono.
- **Modelo ligero (~400 KB)**: primitivas con biselado en lugar de mallas densas, para que el visor cargue rápido en teléfonos modestos.
- **`car.png`** se renderiza con la misma escena, para que la imagen fija coincida con el modelo si el visor 3D falla.
