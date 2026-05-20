#!/bin/zsh

# sadutil - Steinberg Automated Deployment Utility
#
# This script automates downloading Steinberg artifacts (PKG/DMG), validating their signing Team ID, and installing them.
#
# Logging:
# - Logs are written to $SADUTIL_LOG
# - Use the `logger` helper for consistent timestamped log entries

# Temporary working directory (auto-generated per run)
TMP_DIR=$(mktemp -d -t sadutil)/

# Log file path
SADUTIL_LOG="/private/var/log/sadutil.log"

# Path to Steinberg Install Assistant executable
SIA_EXEC="/Library/Application Support/Steinberg/Install Assistant/Steinberg Install Assistant.app/Contents/MacOS/Steinberg Install Assistant"

# Ensure the script is running as root; otherwise exit
verify_root() {
# verify running as root
    if [[ $(id -u) -ne 0 ]]; then
        echo "must be run as root"
        exit 1
    fi
}

# Create the log file if it does not already exist
create_log() {
    # If the log file does not exist, create it
    if [ ! -f "$SADUTIL_LOG" ]; then
        # Create the log file
        /usr/bin/touch "$SADUTIL_LOG"
        logger "Log file created"
    fi
}

# Timestamped logging helper that appends to the log file and echoes to stdout
logger() {
    echo -e "$( date +%Y-%m-%d\ %H:%M:%S ): ${1}" | tee -a "${SADUTIL_LOG}"
}

# Download a PKG artifact to the temporary directory
# $1 = artifact path segment (e.g., "sia-mac") appended to https://www.steinberg.net/
download_pkg() {
    local url="https://www.steinberg.net/""$1"
    local dest="$TMP_DIR""$1"".pkg"
    /usr/bin/curl --location --silent "$url" -o "$dest"
    logger "Downloading ${dest}"
}

# Download a DMG artifact to the temporary directory
# $1 = artifact path segment (e.g., "sam-mac") appended to https://www.steinberg.net/
download_dmg() {
    local url="https://www.steinberg.net/""$1"
    local dest="$TMP_DIR""$1"".dmg"
    /usr/bin/curl --location --silent "$url" -o "$dest"
    logger "Downloading ${dest}"
}

# Verify the signing Team ID of a PKG (either a directly downloaded PKG or a PKG inside a mounted DMG)
# Expected Team ID is defined by `expected_teamid`. Exits on mismatch.
# $1 = artifact identifier (e.g., "sia-mac", "sam-mac")
verify_teamid() {
    local expected_teamid="5PMY476BJ6"
    # Determine artifact type based on argument
    if [[ "$1" == "sia-mac" ]]; then
        local pkg="$TMP_DIR""$1"".pkg"
    elif [[ "$1" == "sam-mac" || "$1" == "slm-mac" || "$1" == "smb-mac" ]]; then
        local mount_point="/Volumes/$1"
        # Find the first .pkg inside the mounted volume (handles names with spaces)
        local pkg=$(find "$mount_point" -maxdepth 1 -name "*.pkg" -print -quit)
        if [ -z "$pkg" ]; then
            logger "No .pkg found in $mount_point"
            exit 1
        fi
    fi
    # Extract the Team ID from spctl assessment output
    local teamid=$(/usr/sbin/spctl --assess -vv --type install "$pkg" 2>&1 | /usr/bin/awk -F '(' '/origin=/ {print $2 }' | tr -d ')')
    if [ "$teamid" == "$expected_teamid" ]; then
        logger "Valid team id - ${teamid}"
    else
        logger "Invalid team id - ${teamid}"
        exit 1
    fi
}

# Install a DMG using Steinberg Install Assistant (SIA)
# - Derives an artifact ID by stripping the trailing "-mac" from $1 (e.g., "sam-mac" -> "sam")
# - Requires SIA to be present at $SIA_EXEC
# $1 = artifact identifier (e.g., "sam-mac")
install_dmg() {
    local dmg_path="$TMP_DIR""$1"".dmg"
    local artifact_id="${1%-mac}"
    # Ensure the Steinberg Install Assistant binary exists
    if [ -f "$SIA_EXEC" ]; then
        logger "Steinberg Install Assistant is installed, installing ${dmg_path} (artifact: ${artifact_id})"
        # Invoke SIA to perform the installation and write status to /tmp/status.log
        "$SIA_EXEC" -install "$dmg_path" --status-file /tmp/status.log --artifact-id "$artifact_id"
        # Give SIA a moment to initialize/process (tweak as needed)
        sleep 10
    else
        logger "Steinberg Install Assistant is not installed, exiting"
        exit 1
    fi
}

# Attach/mount a DMG at a deterministic mount point and log the result
# $1 = artifact identifier (e.g., "sam-mac")
attach_dmg() {
    local dmg_path="$TMP_DIR""$1"".dmg"
    local mount_point="/Volumes/$1"
    
    if [ -z "$dmg_path" ]; then
        logger "No DMG path provided."
        exit 1
    fi
    logger "Attaching $dmg_path..."
    # Attempt to mount the DMG and capture the output
    local mount_output=$(hdiutil attach "$dmg_path" -mountpoint "$mount_point" 2>&1)
    local status=$?
    if [ $status -eq 0 ]; then
        # Derive the actual mount point from hdiutil output (last path under /Volumes)
        mount_point=$(echo "$mount_output" | awk '/\/Volumes\// { print $NF }' | tail -1)
        logger "Attach success - ${dmg_path} to ${mount_point}"
    else
        logger "Attach failure - ${dmg_path}."
        exit 1
    fi
}

# Install a PKG directly with the macOS installer tool
# $1 = artifact identifier (e.g., "sia-mac")
install_pkg() {
    local pkg_path="$TMP_DIR""$1"".pkg"
    logger "pkg path - ${pkg_path}"
    installer -pkg "$pkg_path" -target /
    sleep 10
    logger "Installation success - ${1}"
}

# Detach/unmount a mounted DMG and log the result
# $1 = artifact identifier (e.g., "sam-mac")
detach_dmg() {
    local mount_point="/Volumes/""$1"
    local mount_output=$(hdiutil detach "$mount_point" 2>&1)
    local status=$?
    if [ $status -eq 0 ]; then
        logger "Detach success - ${mount_point}"
    else
        logger "Detach failure - ${mount_point}"
        return $status
    fi
}

# Orchestrate the overall workflow for each artifact
main() {
    # Ensure the script is running as root; otherwise exit
    verify_root

    # Ensure the log file exists before we start logging
    create_log

    # Define which artifacts to process
    artifact_cases=(sia-mac sam-mac slm-mac smb-mac)

    for artifact in "${artifact_cases[@]}"; do
        logger "processing artifact: ""$artifact"
        # Determine artifact type based on argument
        if [[ "$artifact" == "sia-mac" ]]; then
            # PKG-based SIA installer
            download_pkg "$artifact"
            verify_teamid "$artifact"
            install_pkg "$artifact"
        elif [[ "$artifact" == "sam-mac" || "$artifact" == "slm-mac" || "$artifact" == "smb-mac" ]]; then
            # DMG-based installers
            download_dmg "$artifact"
            attach_dmg "$artifact"
            verify_teamid "$artifact"
            detach_dmg "$artifact"
            install_dmg "$artifact"
        fi
    done
}

main

exit 0
