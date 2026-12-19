#ifndef HOPLA_MCP_H
#define HOPLA_MCP_H
// Claude などの AI から Hopla を操作するための MCP サーバー (src/mcp.c, src/mcp.lua)
int run_mcp(void);         // hopla --mcp
int run_mcp_setup(void);   // hopla --mcp-setup (Claude Code に登録する)
#endif
