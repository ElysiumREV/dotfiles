.pragma library

function isLow(level, pluggedIn) {
    return level <= 25 && !pluggedIn
}

function isCritical(level, pluggedIn) {
    return level <= 20 && !pluggedIn
}
