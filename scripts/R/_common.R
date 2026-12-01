# _common.R
# Shared setup sourced by every chapter in the WECA regional indicators report.
# Each chapter sources this file once via:
#   source(here::here("scripts", "R", "_common.R"))
#
# Packages used across the report are loaded here. Chapters and indicator
# scripts load only what is not listed below, after sourcing this file, so
# that their specific dependencies stay visible.

library(tidyverse) # includes lubridate
library(here)
library(janitor)
library(readxl)
library(glue)

source(here::here("scripts", "R", "theme_weca.R"))
source(here::here("scripts", "R", "helpers.R"))
source(here::here("scripts", "R", "fact_helpers.R"))
source(here::here("scripts", "R", "collate_fact.R"))
source(here::here("scripts", "R", "reporting_table.R"))
source(here::here("scripts", "R", "dim_data.R"))
source(here::here("scripts", "R", "summary_tables.R"))
