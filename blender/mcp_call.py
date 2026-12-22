"""Cliente MCP mínimo: lanza `uvx blender-mcp` (stdio) y llama a sus herramientas.

Uso: python mcp_call.py list
     python mcp_call.py <herramienta> '<json args>'
     python mcp_call.py execute_blender_code @script.py
"""
import asyncio, json, os, sys, tempfile
from mcp import ClientSession, StdioServerParameters
from mcp.client.stdio import stdio_client

async def main():
    params = StdioServerParameters(command="uvx", args=["mcp-for-blender"])
    async with stdio_client(params) as (r, w):
        async with ClientSession(r, w) as s:
            await s.initialize()
            if sys.argv[1] == "list":
                for t in (await s.list_tools()).tools:
                    print(t.name, "-", (t.description or "").split("\n")[0][:90])
                return
            name, arg = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "{}"
            if arg.startswith("@"):
                args = {"code": open(arg[1:]).read()}
            else:
                args = json.loads(arg)
            res = await s.call_tool(name, args)
            for i, c in enumerate(res.content):
                if getattr(c, "type", "") == "image":
                    import base64
                    out = os.path.join(tempfile.gettempdir(), f"look_{i}.png")
                    open(out, "wb").write(base64.b64decode(c.data))
                    print("imagen:", out)
                else:
                    print(getattr(c, "text", c))

asyncio.run(main())
