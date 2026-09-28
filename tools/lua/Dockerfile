# Toolchain for static checks and unit tests, so nothing is installed on the host:
#   - Lua 5.1 (lua5.1, luac5.1): Kahlua, the game's Lua VM, follows Lua 5.1 syntax.
#   - glslang (glslangValidator): compiles the mod's GLSL shaders before they reach the game.
# Build: docker build -t total-blindness-lua tools/lua   (use the tag total-blindness-lua:latest)
FROM alpine:3.20
RUN apk add --no-cache lua5.1 glslang
WORKDIR /repo
