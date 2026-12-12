#!/bin/sh
# Testleri çalıştırır. Tam Xcode yoksa Testing kütüphanesinin yolunu elle verir.
cd "$(dirname "$0")/.." || exit 1
dev=$(xcode-select -p)/Library/Developer
if [ -d "$dev/Frameworks/Testing.framework" ]; then
    set -- -Xswiftc -F -Xswiftc "$dev/Frameworks" \
        -Xlinker -F -Xlinker "$dev/Frameworks" \
        -Xlinker -rpath -Xlinker "$dev/Frameworks" \
        -Xlinker -rpath -Xlinker "$dev/usr/lib" "$@"
fi
exec swift test "$@"
