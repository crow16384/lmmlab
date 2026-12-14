#!/usr/bin/env bash
# lmmlab version stamp tool — canonical Satis-pattern (owner ruling 2026-11-20:
# the SAME script structure in every package; NO version reference is ever
# missed by hand). DESCRIPTION is the single source of truth. The package
# version is packageVersion("lmmlab") at RUNTIME (session drift checks read it
# live), so there are NO hardcoded version stamps in R/.
#
# Usage: ./update-version.sh [<x.y.z>] [--rebuild-site]
#   - <x.y.z> (optional): bump DESCRIPTION first (a release is exactly 3
#     numeric components). Omit it for an idempotent re-stamp from DESCRIPTION
#     (the Satis no-arg behavior).
#   1. VERSION is read from DESCRIPTION.
#   2. Stamped files updated idempotently (safe to re-run):
#      - NEWS.md: development-header promotion + stub if missing + blank-line
#        guard before every version heading (pkgdown silently swallows a heading
#        glued to a paragraph — whole releases vanish from the changelog)
#      - _pkgdown.yml news releases: PREPENDS an entry (history preserved, anchor
#        lmmlab-XYZ; 2-space entries match this file's style) unless one exists
#      - README.md: version badge IF present (lmmlab has none by design — runtime)
#      - inst/validation/*.md stamps IF present (lmmlab ships none)
#      - audit: stale version stamps + semantic version refs (review by eye)
#   3. --rebuild-site runs Rscript build-docs.R (OFFLINE pkgdown) — never the online
#      build_site() directly.
set -euo pipefail
cd "$(dirname "$0")"

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'

# --- args: optional version bump + optional --rebuild-site (any order) ---------
REBUILD=0; NEWVER=""
for a in "$@"; do
    case "$a" in
        --rebuild-site) REBUILD=1 ;;
        -h|--help) sed -n '2,25p' "$0"; exit 0 ;;
        *) NEWVER="$a" ;;
    esac
done

if [[ ! -f "DESCRIPTION" ]]; then
    echo -e "${RED}Error: DESCRIPTION not found. Run from the package root.${NC}" >&2
    exit 1
fi

# --- optional DESCRIPTION bump (release = exactly x.y.z) -----------------------
OLD=""
if [[ -n "$NEWVER" ]]; then
    if [[ ! "$NEWVER" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        echo -e "${RED}Error: release versions are exactly x.y.z (got '$NEWVER')${NC}" >&2
        exit 1
    fi
    OLD=$(grep "^Version:" DESCRIPTION | sed 's/Version: *//' | tr -d '[:space:]')
    sed -i '' "s/^Version: .*/Version: ${NEWVER}/" DESCRIPTION
    echo -e "${GREEN}OK  DESCRIPTION: ${OLD} -> ${NEWVER}${NC}"
fi

# --- VERSION = DESCRIPTION truth ----------------------------------------------
VERSION=$(grep "^Version:" DESCRIPTION | sed 's/Version: *//' | tr -d '[:space:]')
if [[ ! "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo -e "${RED}Error: could not extract a X.Y.Z version from DESCRIPTION (got '$VERSION')${NC}" >&2
    exit 1
fi
TODAY=$(date +%F)
ANCHOR="lmmlab-$(echo "$VERSION" | tr -d '.')"
echo -e "${GREEN}Found version: ${VERSION} (anchor #${ANCHOR}, date ${TODAY})${NC}"

# --- README.md version badge (lmmlab has none by design — version is runtime) --
if [[ -f README.md ]] && grep -q "^> \*\*Version:\*\* [0-9]" README.md; then
    sed -E -i.bak 's/^(> \*\*Version:\*\* )[0-9][0-9.]*/\1'"${VERSION}"'/' README.md && rm -f README.md.bak
    echo -e "${GREEN}OK  README.md header -> ${VERSION}${NC}"
else
    echo -e "${GREEN}OK  README.md: no version badge (version is runtime packageVersion) — nothing to stamp${NC}"
fi

# --- NEWS.md ------------------------------------------------------------------
if [[ -f "NEWS.md" ]]; then
    if grep -q "^# lmmlab.*[Dd]evelopment" NEWS.md; then
        # The promotion regex MUST be development-qualified: an unqualified
        # "^# lmmlab .*$" rewrites EVERY historical section heading to the new
        # version, pkgdown dedupes the anchors and the changelog history
        # vanishes while the build still exits 0 (Satis 0.8.16 trap; it bit
        # this repo too - the 0.0.1 section was flattened in a7b6014).
        sed -E -i.bak "s/^# lmmlab .*[Dd]evelopment.*\$/# lmmlab ${VERSION}/" NEWS.md && rm -f NEWS.md.bak
        echo -e "${GREEN}OK  NEWS.md development header promoted to ${VERSION}${NC}"
    elif grep -q "^# lmmlab ${VERSION}\$" NEWS.md; then
        echo -e "${GREEN}OK  NEWS.md already has a ${VERSION} section${NC}"
    else
        # Insert a stub BEFORE the first version heading, after any leading
        # lineage comments (BSD-sed-safe; preserves the header comment block).
        sec="# lmmlab ${VERSION}"$'\n\n## New features\n\n- (fill in)'
        if grep -q "^# lmmlab " NEWS.md; then
            printf '%s\n\n' "$sec" > NEWS.sec
            awk 'BEGIN{while((getline l < "NEWS.sec")>0) s=s l "\n"} !ins && /^# lmmlab /{printf "%s", s; ins=1} {print}' NEWS.md > NEWS.tmp && mv NEWS.tmp NEWS.md
            rm -f NEWS.sec
        else
            { printf '%s\n\n' "$sec"; cat NEWS.md; } > NEWS.tmp && mv NEWS.tmp NEWS.md
        fi
        echo -e "${YELLOW}OK  NEWS.md: inserted ${VERSION} stub — fill in the release notes${NC}"
    fi
    # Blank-line guard: a version heading glued to the previous paragraph is
    # swallowed by pkgdown's NEWS parser (silent section loss).
    awk '/^#{1,2} lmmlab [0-9]/ { if (NR > 1 && prev !~ /^[ \t]*$/) print "" } { print; prev=$0 }' \
        NEWS.md > NEWS.md.tmp && mv NEWS.md.tmp NEWS.md
    echo -e "${GREEN}OK  NEWS.md version headings blank-line-guarded${NC}"
else
    echo -e "${YELLOW}WARN NEWS.md not found${NC}" >&2
fi

# --- _pkgdown.yml news releases (2-space entries, lmmlab-XYZ anchor) -----------
if [[ -f "_pkgdown.yml" ]]; then
    if grep -qF "text: \"Version ${VERSION}\"" _pkgdown.yml; then
        echo -e "${GREEN}OK  _pkgdown.yml releases already lists Version ${VERSION}${NC}"
    elif grep -q "^  releases:" _pkgdown.yml; then
        awk -v v="$VERSION" -v a="$ANCHOR" '
            /^  releases:/ { print; printf "  - text: \"Version %s\"\n    href: news/index.html#%s\n", v, a; next }
            { print }
        ' _pkgdown.yml > _pkgdown.yml.tmp && mv _pkgdown.yml.tmp _pkgdown.yml
        echo -e "${GREEN}OK  _pkgdown.yml releases: prepended Version ${VERSION} (#${ANCHOR})${NC}"
    else
        echo -e "${YELLOW}WARN _pkgdown.yml has no '  releases:' block${NC}" >&2
    fi
else
    echo -e "${YELLOW}WARN _pkgdown.yml not found${NC}" >&2
fi

# --- inst/validation/*.md stamps (lmmlab ships none; kept for pattern parity) --
if compgen -G "inst/validation/*.md" > /dev/null; then
    sed -E -i.bak \
        -e 's/(\*\*lmmlab Version:\*\* )[0-9]+\.[0-9]+\.[0-9]+/\1'"${VERSION}"'/g' \
        -e 's/(\*\*Package:\*\* lmmlab v)[0-9]+\.[0-9]+\.[0-9]+/\1'"${VERSION}"'/g' \
        -e 's/(\*\*(Last Updated|Validation Updated):\*\* )[0-9]{4}-[0-9]{2}-[0-9]{2}/\1'"${TODAY}"'/g' \
        inst/validation/*.md && rm -f inst/validation/*.md.bak
    echo -e "${GREEN}OK  inst/validation/*.md stamps -> ${VERSION} / ${TODAY}${NC}"
fi

# --- audit: every stamp must now agree -----------------------------------------
STALE=""
if grep -qF "Version ${VERSION}" _pkgdown.yml 2>/dev/null || [[ ! -f _pkgdown.yml ]]; then :; else
    STALE="${STALE}${STALE:+; }_pkgdown.yml releases missing Version ${VERSION}"
fi
if grep -q "^# lmmlab ${VERSION}\$" NEWS.md 2>/dev/null; then :; else
    STALE="${STALE}${STALE:+; }NEWS.md has no '# lmmlab ${VERSION}' heading"
fi
if [[ -n "$STALE" ]]; then
    echo -e "${YELLOW}WARN stamp audit: ${STALE}${NC}" >&2
else
    echo -e "${GREEN}OK  audit: _pkgdown releases + NEWS heading read ${VERSION}${NC}"
fi
# Stale OLD-version mentions after a bump (semantic history may legitimately keep
# them — review by eye; generated/history dirs excluded).
if [[ -n "$OLD" && "$OLD" != "$VERSION" ]]; then
    HITS=$(grep -rInF "$OLD" --exclude-dir=.git --exclude-dir=docs --exclude-dir=design \
        --exclude-dir=project-docs --exclude-dir=pkgdown --exclude-dir=lmmlab.Rcheck --exclude-dir=.Rproj.user \
        --exclude='*.tar.gz' --exclude='*.bak' --exclude='update-version.sh' . || true)
    if [[ -n "$HITS" ]]; then
        echo -e "${YELLOW}INFO files still mentioning ${OLD} (semantic/history — review by eye):${NC}"
        echo "$HITS"
    fi
fi
echo -e "${YELLOW}INFO vignette version references (semantic — review by eye):${NC}"
grep -rn "[0-9]\+\.[0-9]\+\.[0-9]\+" vignettes/*.Rmd 2>/dev/null | grep -i "lmmlab v\|version" || echo "     none"

# --- optional site rebuild ------------------------------------------------------
if [[ "$REBUILD" == "1" ]]; then
    echo -e "${YELLOW}Rebuilding pkgdown site (offline Rscript build-docs.R)...${NC}"
    Rscript build-docs.R || { echo -e "${RED}Error: site build failed${NC}" >&2; exit 1; }
    grep -qF "${VERSION}</small>" docs/index.html \
        && echo -e "${GREEN}OK  docs/index.html navbar releases shows Version ${VERSION}${NC}" \
        || echo -e "${YELLOW}WARN docs/index.html navbar does NOT show Version ${VERSION}${NC}" >&2
fi

echo ""
echo -e "${GREEN}======================================${NC}"
echo -e "${GREEN}Version update complete: ${VERSION}${NC}"
echo -e "${GREEN}======================================${NC}"
echo ""
echo "Files updated:"
echo "  • DESCRIPTION (source of truth; bumped here only if a version arg was given)"
echo "  • NEWS.md, _pkgdown.yml releases"
echo "  • package version is runtime packageVersion — no R/ or inst/app stamps to change"
if [[ "$REBUILD" == "1" ]]; then
    echo "  • docs/ (rebuilt via build-docs.R)"
fi
echo ""
echo "Next steps:"
echo "  1. Review changes: git diff"
echo "  2. Fill in the NEWS.md release notes if a stub was inserted"
echo "  3. Commit BEFORE tagging: tag must point at the commit carrying ${VERSION} everywhere"
echo "  4. release tarball + R CMD check"
if [[ "$REBUILD" != "1" ]]; then
    echo "  5. Rebuild site: ./update-version.sh --rebuild-site"
fi
