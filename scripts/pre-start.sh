#!/bin/sh
# PRE_START_SCRIPT of the image: runs every configuration step before Paper starts.
set -eu

script_dir=$(dirname "$0")
sh "$script_dir/configure-claims.sh"
sh "$script_dir/configure-qualityarmory-prices.sh"
sh "$script_dir/configure-qualityarmory-combat.sh"
sh "$script_dir/configure-qualityarmory-resourcepack.sh"
sh "$script_dir/generate-qualityarmory-sell-table.sh"
