#!/bin/bash

if test -d "$HOME/gtk.bak"; then
	echo "remove $HOME/gtk.bak first"
	exit
fi

set -e

cd $HOME/src/ardour-build-tools
git pull

mv $HOME/gtk $HOME/gtk.bak || true

rm -rf $HOME/src/stack
mkdir -p $HOME/src/stack
cd $HOME/src/stack

time ../ardour-build-tools/build-stack -j8 2>&1 | tee $HOME/build_stack.log

cd $HOME/src/ardour-build-tools
git log -n 1 --pretty="format:%H" -- build-stack > ${HOME}/gtk/.vers
