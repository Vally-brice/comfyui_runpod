FROM python:3.13-slim-bookworm

ENV DEBIAN_FRONTEND=noninteractive \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1 \
    COMFYUI_DIR=/workspace/ComfyUI \
    PYTORCH_INDEX_URL=https://download.pytorch.org/whl/cu128

ARG CACHE_BUST=manual
ARG COMFYUI_REF=
ARG COMFYUI_MANAGER_REF=
ARG COMFYUI_KJNODES_REF=
ARG COMFYUI_QWENVL_REF=
ARG COMFYUI_WD14_TAGGER_REF=
ARG COMFYUI_ESSENTIALS_REF=
ARG COMFYUI_ULTIMATE_SD_UPSCALE_REF=
ARG RGTHREE_COMFY_REF=
ARG WAS_NODE_SUITE_REF=

WORKDIR /workspace

RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    ca-certificates \
    cmake \
    ffmpeg \
    git \
    libgl1 \
    libglib2.0-0 \
    libgomp1 \
    libsm6 \
    libxext6 \
    libxrender1 \
    wget \
    && rm -rf /var/lib/apt/lists/*

RUN echo "Cache bust: ${CACHE_BUST}" \
    && git clone https://github.com/Comfy-Org/ComfyUI.git "$COMFYUI_DIR" \
    && if [ -n "$COMFYUI_REF" ]; then git -C "$COMFYUI_DIR" checkout "$COMFYUI_REF"; fi

WORKDIR $COMFYUI_DIR

COPY requirements-runpod.txt /workspace/requirements-runpod.txt

RUN python -m pip install --upgrade pip setuptools wheel \
    && pip install torch torchvision torchaudio --index-url "$PYTORCH_INDEX_URL" \
    && pip install -r requirements.txt \
    && pip install -r /workspace/requirements-runpod.txt

RUN set -eux; \
    maybe_checkout() { repo_dir="$1"; ref="$2"; if [ -n "$ref" ]; then git -C "$repo_dir" checkout "$ref"; fi; }; \
    mkdir -p custom_nodes; \
    git clone https://github.com/ltdrdata/ComfyUI-Manager custom_nodes/comfyui-manager; \
    maybe_checkout custom_nodes/comfyui-manager "$COMFYUI_MANAGER_REF"; \
    git clone https://github.com/kijai/ComfyUI-KJNodes custom_nodes/ComfyUI-KJNodes; \
    maybe_checkout custom_nodes/ComfyUI-KJNodes "$COMFYUI_KJNODES_REF"; \
    git clone https://github.com/1038lab/ComfyUI-QwenVL custom_nodes/ComfyUI-QwenVL; \
    maybe_checkout custom_nodes/ComfyUI-QwenVL "$COMFYUI_QWENVL_REF"; \
    git clone https://github.com/pythongosssss/ComfyUI-WD14-Tagger custom_nodes/ComfyUI-WD14-Tagger; \
    maybe_checkout custom_nodes/ComfyUI-WD14-Tagger "$COMFYUI_WD14_TAGGER_REF"; \
    git clone https://github.com/cubiq/ComfyUI_essentials custom_nodes/ComfyUI_essentials; \
    maybe_checkout custom_nodes/ComfyUI_essentials "$COMFYUI_ESSENTIALS_REF"; \
    git clone https://github.com/ssitu/ComfyUI_UltimateSDUpscale custom_nodes/ComfyUI_UltimateSDUpscale; \
    maybe_checkout custom_nodes/ComfyUI_UltimateSDUpscale "$COMFYUI_ULTIMATE_SD_UPSCALE_REF"; \
    git clone https://github.com/rgthree/rgthree-comfy custom_nodes/rgthree-comfy; \
    maybe_checkout custom_nodes/rgthree-comfy "$RGTHREE_COMFY_REF"; \
    git clone https://github.com/ltdrdata/was-node-suite-comfyui custom_nodes/was-node-suite-comfyui; \
    maybe_checkout custom_nodes/was-node-suite-comfyui "$WAS_NODE_SUITE_REF"

COPY custom_nodes/ /workspace/ComfyUI/custom_nodes/
COPY extra_model_paths.yaml runpod_handler.py /workspace/ComfyUI/

RUN set -eux; \
    for req in custom_nodes/*/requirements.txt; do \
        if [ -f "$req" ]; then pip install -r "$req"; fi; \
    done

CMD ["python", "/workspace/ComfyUI/runpod_handler.py"]


# LTX-2.5 (ComfyUI-GGUF-Loader)
RUN git clone https://github.com/ChrisColeTech/ComfyUI-GGUF-Loader custom_nodes/ComfyUI-GGUF-Loader && (pip install -r custom_nodes/ComfyUI-GGUF-Loader/requirements.txt || true) && pip install --upgrade gguf opencv-python-headless


# ControlNet preprocessors (OpenPose, depth...) - models cached on the network volume
ENV AUX_ANNOTATOR_CKPTS_PATH=/runpod-volume/models/annotators
RUN git clone https://github.com/Fannovel16/comfyui_controlnet_aux custom_nodes/comfyui_controlnet_aux && pip install -r custom_nodes/comfyui_controlnet_aux/requirements.txt


# OpenPose editor (OEKonva) - draws the edited skeleton
RUN git clone https://github.com/Endericedragon/comfyui-openpose-editor-konva custom_nodes/comfyui-openpose-editor-konva && (pip install -r custom_nodes/comfyui-openpose-editor-konva/requirements.txt || true)

# Face swap ReActor - visages identiques (Elena / Marc) - modeles inclus dans l'image
RUN git clone --depth=1 https://github.com/Gourieff/ComfyUI-ReActor custom_nodes/ComfyUI-ReActor && pip install -r custom_nodes/ComfyUI-ReActor/requirements.txt && pip install onnxruntime-gpu && mkdir -p models/insightface/models models/facerestore_models && wget -q -O models/insightface/inswapper_128.onnx https://huggingface.co/datasets/Gourieff/ReActor/resolve/main/models/inswapper_128.onnx && wget -q -O models/facerestore_models/GFPGANv1.4.pth https://huggingface.co/datasets/Gourieff/ReActor/resolve/main/models/facerestore_models/GFPGANv1.4.pth
