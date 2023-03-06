#!/bin/bash

pushd "`/usr/bin/dirname \"$0\"`" > /dev/null; this_script_dir="`pwd`"; popd > /dev/null

cat >> ~/.zshrc << EOF
export -U PATH=\$HOME/bin:\$HOME/gtk/inst/bin/:/usr/local/bin:\$PATH
export PKG_CONFIG_PATH=\$HOME/gtk/inst/lib/pkgconfig/:/usr/lib/pkgconfig:/usr/share/pkgconfig/
EOF

cat >>  ~/.ardour-build-stack.rc << EOF
SRCCACHE=\$HOME/src/cache/
EOF

mkdir -p ~/bin
cp "$this_script_dir/rebuild_stack.sh" ~/bin/

#mkdir -p ~/src
#git clone git://git.ardour.org/ardour/ardour-build-tools
#git clone gitea@git.ardour.org:/ardour/ardour-build-tools
