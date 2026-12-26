# Replace the source package and collect only the byte helpers this module uses.
1 {
    :more
    $! {
        N
        b more
    }
    s/^[^\n]*/package mois.compiler.project/
    s/\nimport mpkg\.[^\n]*//g
    # Only mpkg selects versions. Retain format, constraint and cycle checks.
    s|    // BEGIN version selection.*    // END version selection\n\n||
    # The compiler embeds its own byte reader and runtime file check.
    s/import moilang\.library\.runtime\.files\.Files/import moilang.library.runtime.Runtime/g
    s/Files\.exists(/Runtime.fileExists(/g
    s/Files\.readBytes(/readBytes(/g
    s/Runtime\.readBytes(/readBytes(/g
    # Keep the pinned package declarations in the compiler's explicit spelling.
    s/: int\([^[:alnum:]_]\)/: int32\1/g
    /textBytes(/s/^[^\n]*/&\nimport mois.compiler.runtime.textBytes/
    /bytesText(/s/^[^\n]*/&\nimport mois.compiler.runtime.bytesText/
    s/^[^\n]*/&\nimport mois.compiler.runtime/
}
