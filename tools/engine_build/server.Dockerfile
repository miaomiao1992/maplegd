# Builds the trimmed Linux dedicated-server export template (server.py) on Debian bookworm, the base of the server
# container, so the binary links against the same glibc. Used by build_templates.ps1:
#   docker build -f server.Dockerfile --build-arg GODOT_COMMIT=<hash> --build-arg GODOT_STATUS=beta2 -t maple-godot-server .
FROM debian:bookworm

RUN apt-get update \
	&& apt-get install -y --no-install-recommends build-essential pkg-config git ca-certificates scons \
		python3 python3-zstandard \
	&& rm -rf /var/lib/apt/lists/*

ARG GODOT_COMMIT
RUN git init -q /godot \
	&& cd /godot \
	&& git remote add origin https://github.com/godotengine/godot.git \
	&& git fetch -q --depth 1 origin "$GODOT_COMMIT" \
	&& git checkout -q FETCH_HEAD

ARG GODOT_STATUS
COPY server.py /server.py
RUN cd /godot \
	&& GODOT_VERSION_STATUS="$GODOT_STATUS" BUILD_NAME=src \
		scons platform=linuxbsd arch=x86_64 target=template_release profile=/server.py -j"$(nproc)"
