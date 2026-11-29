FROM itzg/minecraft-server:java25

LABEL org.opencontainers.image.title="Szydlowski Survival"
LABEL org.opencontainers.image.description="Minecraft Java Paper server"

ENV ICON=/opt/minecraft/server-icon.png \
    OVERRIDE_ICON=TRUE \
    INIT_MEMORY=1G \
    STOP_DURATION=90 \
    CFG_CLAIM_BLOCK_PRICE=10.0 \
    QA_GUN_PRICE_MULTIPLIER=4 \
    QA_AMMO_PRICE_MULTIPLIER=300 \
    QA_GUN_DAMAGE_MULTIPLIER=0.6 \
    QA_PISTOL_DAMAGE_MULTIPLIER=1.0 \
    QA_HEADSHOT_MULTIPLIER=1.3 \
    QA_GUN_MAX_SHOT_DAMAGE=5 \
    QA_GUN_MAX_DPS=10 \
    QA_GUN_MAX_HEADSHOT_DAMAGE=10 \
    QA_RESOURCEPACK_URL=https://github.com/pkatek/szydlowski-survival-resourcepack/releases/latest/download/szydlowski-survival.zip \
    PRE_START_SCRIPT=/opt/minecraft/pre-start.sh

HEALTHCHECK --start-period=5m --interval=30s --timeout=10s --retries=5 CMD mc-health

COPY server-icon.png /opt/minecraft/server-icon.png
COPY scripts/*.sk /plugins/Skript/scripts/
COPY config/scoreboards.yml /plugins/SimpleScore/scoreboards.yml
COPY config/griefprevention-economy.json /opt/minecraft/griefprevention-economy.json
COPY --chmod=755 scripts/configure-claims.sh scripts/configure-qualityarmory-prices.sh scripts/configure-qualityarmory-combat.sh scripts/configure-qualityarmory-resourcepack.sh scripts/generate-qualityarmory-sell-table.sh scripts/pre-start.sh /opt/minecraft/
