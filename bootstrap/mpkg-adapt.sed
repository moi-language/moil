# Replace the source package and collect only the byte helpers this module uses.
1 {
    :more
    $! {
        N
        b more
    }
    s/^[[:print:]]*/package moi.compiler.project/
    s/\nimport mpkg\.[[:print:]]*//g
    # Only mpkg selects versions. Retain format, constraint and cycle checks.
    s|    // BEGIN version selection.*    // END version selection\n\n||
    s|// Adapted from [^ ]*/moil\.|// Adapted from moi-language/moil.|
    s/"moi[s]\.compiler"/"moi.compiler"/g
    # The compiler embeds its own byte reader and runtime file check.
    s/import moilang\.library\.runtime\.files\.Files/import moilang.library.runtime.Runtime/g
    s/Files\.exists(/Runtime.fileExists(/g
    s/Files\.readBytes(/readBytes(/g
    s/Runtime\.readBytes(/readBytes(/g
    # Keep the pinned package declarations in the compiler's explicit spelling.
    s/: int\([^[:alnum:]_]\)/: int32\1/g
    /textBytes(/s/^[[:print:]]*/&\nimport moi.compiler.runtime.textBytes/
    /bytesText(/s/^[[:print:]]*/&\nimport moi.compiler.runtime.bytesText/
    s/^[[:print:]]*/&\nimport moi.compiler.runtime/
}
