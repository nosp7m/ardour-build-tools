#!/bin/bash
# this script creates a windows32/64bit build-stack for Ardour
# cross-compiled on GNU/Linux using gcc-8.2 (debian buster)
#
# It is intended to run in a pristine chroot or VM of a minimal debian system.
#
### Quick Start ###############################################################
#
# sudo apt-get install cowbuilder util-linux
# sudo mkdir -p /var/cache/pbuilder/buster-amd64/aptcache
#
# sudo cowbuilder --create \
#     --basepath /var/cache/pbuilder/buster-amd64/base.cow \
#     --distribution buster \
#     --debootstrapopts --arch --debootstrapopts amd64
#
### 'interactive build'
#
# sudo cowbuilder --login \
#     --bindmounts "/var/tmp /home/ardour"
#     --basepath /var/cache/pbuilder/buster-amd64/base.cow
#
### now, inside cowbuilder (/var/tmp/ and /home/ardour is shared with host)
#
# /var/tmp/this_script.sh       ### replace with path to *this* script :)
#
### ccache helps a lot to speed up recompiles. see also
### https://wiki.ubuntu.com/PbuilderHowto#Integration_with_ccache
###
### add the following to /etc/pbuilderrc
#> # ccache
#> sudo mkdir -p /var/cache/pbuilder/ccache
#> sudo chmod a+w /var/cache/pbuilder/ccache
#> export CCACHE_DIR="/var/cache/pbuilder/ccache"
#> export PATH="/usr/lib/ccache:${PATH}"
#> EXTRAPACKAGES=ccache
#> BINDMOUNTS="${CCACHE_DIR}${BINDMOUNTS:+:$BINDMOUNTS}"
###
###############################################################################

### influential environment variables

: ${MAKEFLAGS=-j4}
: ${STACKCFLAGS="-O2 -g"}

: ${SRCDIR=/var/tmp/winsrc}  # source-code .tgz cache
: ${TMPDIR=/var/tmp}         # package is built (and zipped) here.

: ${ROOT=/home/ardour} # everything else happens below here :)
                       # src, build and stack-install

pushd "`/usr/bin/dirname \"$0\"`" > /dev/null; this_script_dir="`pwd`"; popd > /dev/null

###############################################################################

if [ "$(id -u)" != "0" -a -z "$SUDO" ]; then
	echo "This script must be run as root" 1>&2
	exit 1
fi

###############################################################################
set -e

echo "Target: 64bit Windows (x86_64)"
XPREFIX=x86_64-w64-mingw32
HPREFIX=x86_64
MFAMILY=x86_64
MCPU=x86_64
WARCH=w64
BOOST_ADDRESS_MODEL=64
DEBIANPKGS="mingw-w64"

case $DIST in
	buster)
		MINGWVERS="8.3"
		;;
	bullseye)
		MINGWVERS="10.2"
		;;
	bookworm)
		MINGWVERS="12.2"
		;;
	trixie)
		MINGWVERS="12.2"
		;;
	*)
		MINGWVERS="13.2"
		;;
esac

if test "$DIST" = "buster"; then
	DEBIANPKGS="$DEBIANPKGS python"
else
	DEBIANPKGS="$DEBIANPKGS python3 python-is-python3 python3-packaging python3-setuptools"
fi

apt-get -y install build-essential \
	${DEBIANPKGS} \
	git autoconf automake libtool pkg-config \
	curl unzip ed yasm cmake ca-certificates \
	nsis subversion ocaml-nox gperf meson

# use posix threads (needed for std::mutex et al)
update-alternatives --set-selections << EOF
i686-w64-mingw32-g++         manual   /usr/bin/i686-w64-mingw32-g++-posix
i686-w64-mingw32-gcc         manual   /usr/bin/i686-w64-mingw32-gcc-posix
x86_64-w64-mingw32-g++       manual   /usr/bin/x86_64-w64-mingw32-g++-posix
x86_64-w64-mingw32-gcc       manual   /usr/bin/x86_64-w64-mingw32-gcc-posix
EOF

# use ccache also for mingw64
if test -d /usr/lib/ccache -a -f /usr/bin/ccache; then
	export PATH="/usr/lib/ccache:${PATH}"
	cd /usr/lib/ccache
	test -L ${XPREFIX}-gcc || ln -s ../../bin/ccache ${XPREFIX}-gcc
	test -L ${XPREFIX}-g++ || ln -s ../../bin/ccache ${XPREFIX}-g++
fi

###############################################################################

: ${PREFIX=${ROOT}/win-stack-$WARCH}
: ${BUILDD=${ROOT}/win-build-$WARCH}

###############################################################################

# clean up old buld-stack
rm -rf ${PREFIX}
rm -rf ${BUILDD}

mkdir -p ${SRCDIR}
mkdir -p ${BUILDD}

mkdir -p ${PREFIX}/bin
mkdir -p ${PREFIX}/lib
mkdir -p ${PREFIX}/include

unset PKG_CONFIG_PATH
export PKG_CONFIG_PATH=${PREFIX}/lib/pkgconfig
export XPREFIX
export PREFIX
export SRCDIR

# Note: at some point using mingw's version of pkg-config may become
# relevant, usually via wine or some cross-environment.
# Until then, we use the host's native version with a custom
# PKG_CONFIG_PATH.
export PKG_CONFIG=/usr/bin/pkg-config
#if test -n "$(which ${XPREFIX}-pkg-config)"; then
#	export PKG_CONFIG=`which ${XPREFIX}-pkg-config`
#fi

###############################################################################

function download {
echo "--- Downloading.. $2"
test -f "${SRCDIR}/${1}" || curl -k -L -o "${SRCDIR}/${1}" $2
}

function src {
download "${1}${4}.${2}" $3
cd ${BUILDD}
rm -rf $1
tar xf "${SRCDIR}/${1}${4}.${2}"
cd $1
}

function autoconfconf {
set -e
echo "======= $(pwd) ======="
#CPPFLAGS="-I${PREFIX}/include -DDEBUG$CPPFLAGS" \
	CPPFLAGS="-I${PREFIX}/include$CPPFLAGS" \
	CFLAGS="-I${PREFIX}/include ${STACKCFLAGS} -mstackrealign$CFLAGS" \
	CXXFLAGS="-I${PREFIX}/include ${STACKCFLAGS} -std=gnu++11 -mstackrealign$CXXFLAGS" \
	LDFLAGS="-L${PREFIX}/lib$LDFLAGS" \
	./configure --host=${XPREFIX} --build=${HPREFIX}-linux \
	--prefix=$PREFIX $@
}

function autoconfbuild {
set -e
autoconfconf $@
make $MAKEFLAGS && make install
}

function wafbuild {
set -e
echo "======= $(pwd) ======="
	CC=${XPREFIX}-gcc \
	CXX=${XPREFIX}-g++ \
	CPP=${XPREFIX}-cpp \
	AR=${XPREFIX}-ar \
	LD=${XPREFIX}-ld \
	NM=${XPREFIX}-nm \
	AS=${XPREFIX}-as \
	STRIP=${XPREFIX}-strip \
	RANLIB=${XPREFIX}-ranlib \
	DLLTOOL=${XPREFIX}-dlltool \
	CPPFLAGS="-I${PREFIX}/include$CPPFLAGS" \
	CFLAGS="-I${PREFIX}/include ${STACKCFLAGS} -mstackrealign$CFLAGS" \
	CXXFLAGS="-I${PREFIX}/include ${STACKCFLAGS} -std=gnu++11 -mstackrealign$CXXFLAGS" \
	LDFLAGS="-L${PREFIX}/lib$LDFLAGS" \
	./waf configure --prefix=$PREFIX $@ \
	&& ./waf && ./waf install
}

function mesonbuild {
set -e
meson build/ --cross-file ${BUILDD}/meson-cross.txt --prefix=$PREFIX --libdir=lib --includedir=include "$@"
ninja -C build install ${CONCURRENCY}
}

cat > ${BUILDD}/meson-cross.txt << EOF
[binaries]
c = '/usr/lib/ccache/${XPREFIX}-gcc'
cpp = '/usr/lib/ccache/${XPREFIX}-g++'
ld = '/usr/bin/${XPREFIX}-ld'
ar = '/usr/bin/${XPREFIX}-ar'
strip = '/usr/bin/${XPREFIX}-strip'
windres = '/usr/bin/${XPREFIX}-windres'
pkgconfig = '/usr/bin/pkg-config'

[properties]
c_args = ['-I${PREFIX}/include', '-O2', '-mstackrealign', '-Werror=format=0']
cpp_args = ['-I${PREFIX}/include', '-O2', '-mstackrealign', '-std=gnu++11']
c_link_args = ['-L${PREFIX}/lib']
cpp_link_args = ['-L${PREFIX}/lib']
#sys_root = '$PREFIX'

[paths]
prefix = '$PREFIX'

[host_machine]
system = 'windows'
cpu_family = '$MFAMILY'
cpu = '$MCPU'
endian = 'little'
EOF

###############################################################################
## BUILD STARTS HERE
###############################################################################

### jack headers, .def, .lib, .dll and pkg-config file from jackd 1.9.10
### this is a re-zip of file extracted from official jack releases:
### https://dl.dropboxusercontent.com/u/28869550/Jack_v1.9.10_32_setup.exe
### https://dl.dropboxusercontent.com/u/28869550/Jack_v1.9.10_64_setup.exe

#download jack_win3264.tar.xz http://ardour.org/files/deps/jack_win3264.tar.xz
#cd "$PREFIX"
#tar xf ${SRCDIR}/jack_win3264.tar.xz
#"$PREFIX"/update_pc_prefix.sh ${WARCH}

### jack headers, and pkg-config file from jackd 1.9.10
### this is a 'convenient' re-zip from official jack releases:
### http://jackaudio.org

download jack_headers.tar.gz http://ardour.org/files/deps/jack_headers.tar.gz
cd "$PREFIX"
tar xzf ${SRCDIR}/jack_headers.tar.gz
"$PREFIX"/update_pc_prefix.sh

download drmingw.tar.xz http://ardour.org/files/deps/drmingw.tar.xz
cd ${BUILDD}
rm -rf drmingw
tar xf ${SRCDIR}/drmingw.tar.xz
cp -av drmingw/$WARCH/* "$PREFIX"/

src xz-5.2.2 tar.bz2 http://tukaani.org/xz/xz-5.2.2.tar.bz2
autoconfbuild

src zlib-1.3.2 tar.gz https://zlib.net/fossils/zlib-1.3.2.tar.gz
make -fwin32/Makefile.gcc PREFIX=${XPREFIX}-
make install -fwin32/Makefile.gcc SHARED_MODE=1 \
	INCLUDE_PATH=${PREFIX}/include \
	LIBRARY_PATH=${PREFIX}/lib \
	BINARY_PATH=${PREFIX}/bin

src tiff-4.0.3 tar.gz http://download.osgeo.org/libtiff/old/tiff-4.0.3.tar.gz
autoconfbuild

download jpegsrc.v9a.tar.gz http://www.ijg.org/files/jpegsrc.v9a.tar.gz
cd ${BUILDD}
rm -rf jpeg-9a
tar xzf ${SRCDIR}/jpegsrc.v9a.tar.gz
cd jpeg-9a
autoconfbuild

src libogg-1.3.2 tar.gz http://downloads.xiph.org/releases/ogg/libogg-1.3.2.tar.gz
autoconfbuild

src libvorbis-1.3.4 tar.gz http://downloads.xiph.org/releases/vorbis/libvorbis-1.3.4.tar.gz
autoconfbuild --disable-examples --with-ogg=${PREFIX}

src flac-1.3.2 tar.xz http://downloads.xiph.org/releases/flac/flac-1.3.2.tar.xz
ed Makefile.in << EOF
%s/examples / /
wq
EOF
if test "$DIST" = "bullseye"; then
sed -i 's/_FORTIFY_SOURCE=2/WHATEVER/' configure
fi
autoconfbuild

src opus-1.3.1 tar.gz https://archive.mozilla.org/pub/opus/opus-1.3.1.tar.gz
if test "$DIST" = "bullseye"; then
sed -i 's/_FORTIFY_SOURCE=2/WHATEVER/' configure
fi
autoconfbuild

src libsndfile-1.1.0 tar.xz  http://ardour.org/files/deps/libsndfile-1.1.0-41-gd8503a66.tar.xz -41-gd8503a66
if test "$DIST" = "bullseye"; then
sed -i 's/_FORTIFY_SOURCE=2/WHATEVER/' configure
fi
LDFLAGS=" -lFLAC -lwsock32 -lvorbis -logg -lopus -lwsock32" \
autoconfbuild
ed $PREFIX/lib/pkgconfig/sndfile.pc << EOF
%s/ -lsndfile/ -lsndfile -lvorbis -lvorbisenc -lFLAC -logg -lopus -lwsock32/
wq
EOF

src libsamplerate-0.1.9 tar.gz http://www.mega-nerd.com/SRC/libsamplerate-0.1.9.tar.gz
ed Makefile.in << EOF
%s/ examples tests//
wq
EOF
autoconfbuild

src termcap-1.3.1 tar.gz http://ftpmirror.gnu.org/termcap/termcap-1.3.1.tar.gz
autoconfconf
make install CC=${XPREFIX}-gcc AR=${XPREFIX}-ar RANLIB=${XPREFIX}-ranlib

src readline-8.2 tar.gz http://ftpmirror.gnu.org/readline/readline-8.2.tar.gz
sed -i 's/_POSIXSELECT_H_/RL_TIMEOUT_USE_SELECT/' rlprivate.h
sed -i 's/NEED_EXTERN_PC/__MINGW32__/' terminal.c
patch -p1 << EOF
--- a/input.c	2023-01-05 16:59:35.840285661 +0100
+++ b/input.c	2023-01-05 16:59:41.332070780 +0100
@@ -151,7 +151,9 @@
 
 int _rl_timeout_init (void);
 int _rl_timeout_sigalrm_handler (void);
+#if defined (RL_TIMEOUT_USE_SELECT)
 int _rl_timeout_select (int, fd_set *, fd_set *, fd_set *, const struct timeval *, const sigset_t *);
+#endif
 
 static void _rl_timeout_handle (void);
 #if defined (RL_TIMEOUT_USE_SIGALRM)
@@ -818,7 +820,7 @@
       /* We know at this point that _rl_caught_signal == 0 */
 
 #if defined (__MINGW32__)
-      if (isatty (fd)
+      if (isatty (fd))
 	return (_getch ());	/* "There is no error return." */
 #endif
       result = 0;
EOF
ac_cv_func_setitimer=no ac_cv_func_pselect=no bash_cv_signal_vintage=no bash_cv_posix_signals=no \
autoconfbuild

src expat-2.8.4 tar.xz https://downloads.sourceforge.net/project/expat/expat/2.8.4/expat-2.8.4.tar.xz
autoconfbuild

src libiconv-1.16 tar.gz https://ftp.gnu.org/pub/gnu/libiconv/libiconv-1.16.tar.gz
autoconfbuild --with-included-gettext --with-libiconv-prefix=$PREFIX

src libxml2-2.9.14 tar.gz https://download.gnome.org/sources/libxml2/2.9/libxml2-2.9.14.tar.xz
CFLAGS=" -O0" CXXFLAGS=" -O0" \
autoconfbuild --with-threads=no --with-zlib=$PREFIX --without-python

src libpng-1.6.50 tar.xz https://downloads.sourceforge.net/project/libpng/libpng16/1.6.50/libpng-1.6.50.tar.xz
autoconfbuild

src freetype-2.13.3 tar.gz https://downloads.sourceforge.net/project/freetype/freetype2/2.13.3/freetype-2.13.3.tar.xz
autoconfbuild -with-harfbuzz=no

src fontconfig-2.13.1 tar.bz2 http://www.freedesktop.org/software/fontconfig/release/fontconfig-2.13.1.tar.bz2
ed Makefile.in << EOF
%s/po-conf test/po-conf/
wq
EOF
autoconfbuild --enable-libxml2

src libarchive-3.6.1 tar.gz http://www.libarchive.org/downloads/libarchive-3.6.1.tar.gz
autoconfbuild --disable-bsdtar --disable-bsdcat --disable-bsdcpio --without-openssl --without-cng

src pixman-0.42.2 tar.gz https://www.cairographics.org/releases/pixman-0.42.2.tar.gz
autoconfbuild

src cairo-1.16.0 tar.xz http://cairographics.org/releases/cairo-1.16.0.tar.xz
ed Makefile.in << EOF
%s/ test perf//
wq
EOF
if test "$DIST" = "bullseye"; then
sed -i 's/ -Wp,-D_FORTIFY_SOURCE=2//' configure
fi
ax_cv_c_float_words_bigendian=no \
autoconfbuild --disable-gtk-doc-html --enable-gobject=no --disable-valgrind \
	--enable-interpreter=no --enable-script=no

src libffi-3.5.2 tar.gz https://github.com/libffi/libffi/releases/download/v3.5.2//libffi-3.5.2.tar.gz
autoconfbuild

# for some reason with gettext >= 0.19.4 $PREFIX/share/locale is not populated
# (gettext-0.21 still has this issue).
src gettext-0.22.4 tar.gz http://ftpmirror.gnu.org/gettext/gettext-0.22.4.tar.gz
ed Makefile.in << EOF
%s/ gettext-tools$//
wq
EOF
ed libtextstyle/Makefile.in << EOF
%s/tests adhoc-tests doc//
wq
EOF
ac_cv_header_bcrypt_h=no \
CFLAGS="-O2 -mstackrealign" CXXFLAGS="-O2 -mstackrealign" \
	./configure --host=${XPREFIX} --build=${HPREFIX}-linux --prefix=$PREFIX $@
make $MAKEFLAGS && make install

#src glib-2.64.1 tar.xz http://ftp.gnome.org/pub/gnome/sources/glib/2.64/glib-2.64.1.tar.xz
src glib-2.64.6 tar.xz http://ftp.gnome.org/pub/gnome/sources/glib/2.64/glib-2.64.6.tar.xz
#src glib-2.79.1 tar.xz https://download.gnome.org/sources/glib/2.79/glib-2.79.1.tar.xz
if test "$DIST" = "buster" -o "$DIST" = "bullseye"; then
	mesonbuild -Dinternal_pcre=true
else
	mesonbuild #-Dinternal_pcre=true
fi


src harfbuzz-2.6.7 tar.xz https://www.freedesktop.org/software/harfbuzz/release/harfbuzz-2.6.7.tar.xz
autoconfbuild -without-icu --with-uniscribe

src fribidi-1.0.9 tar.xz https://github.com/fribidi/fribidi/releases/download/v1.0.9/fribidi-1.0.9.tar.xz
mesonbuild -Ddocs=false

################################################################################
apt-get -y install libglib2.0-dev # used for native `glib-mkenums` etc `glib-*`
################################################################################

src pango-1.42.4 tar.xz http://ftp.gnome.org/pub/GNOME/sources/pango/1.42/pango-1.42.4.tar.xz
sed -i "s/^subdir('examples')$//" meson.build
sed -i "s/^subdir('test')$//" meson.build
sed -i "s/^subdir('tools')$//" meson.build
mesonbuild -Dgir=false #-Duse_fontconfig=true

################################################################################
dpkg -P libglib2.0-dev libpcre3-dev || true
################################################################################

src lv2-1.18.2 tar.bz2 http://ardour.org/files/deps/lv2-1.18.2-g611759d.tar.bz2 -g611759d
wafbuild --no-plugins --copy-headers --lv2dir=$PREFIX/lib/lv2

# work around http://dev.drobilla.net/ticket/998
export COMMONPROGRAMFILES="%COMMONPROGRAMFILES%"

src serd-0.30.11 tar.bz2 http://ardour.org/files/deps/serd-0.30.11-g36f1cecc.tar.bz2 -g36f1cecc
wafbuild

src sord-0.16.9 tar.bz2 http://ardour.org/files/deps/sord-0.16.9-gd2efdb2.tar.bz2 -gd2efdb2
wafbuild --no-utils

src sratom-0.6.8 tar.bz2 http://ardour.org/files/deps/sratom-0.6.8-gc46452c.tar.bz2 -gc46452c
wafbuild

src lilv-0.24.13 tar.bz2 http://ardour.org/files/deps/lilv-0.24.13-g71a2ff5.tar.bz2 -g71a2ff5
wafbuild --no-utils

unset COMMONPROGRAMFILES

src curl-7.66.0 tar.bz2 http://curl.haxx.se/download/curl-7.66.0.tar.bz2
autoconfbuild --with-winssl

# libsigc++-3 need need C++17
src libsigc++-2.10.2 tar.xz http://ftp.gnome.org/pub/GNOME/sources/libsigc++/2.10/libsigc++-2.10.2.tar.xz
autoconfbuild

src glibmm-2.62.0 tar.xz http://ftp.gnome.org/pub/GNOME/sources/glibmm/2.62/glibmm-2.62.0.tar.xz
autoconfbuild

# cairomm >= 1.15.x needs libsigc++-3
src cairomm-1.13.1 tar.gz http://cairographics.org/releases/cairomm-1.13.1.tar.gz
autoconfbuild

src pangomm-2.42.0 tar.xz https://download.gnome.org/sources/pangomm/2.42/pangomm-2.42.0.tar.xz
autoconfbuild

src fftw-3.3.8 tar.gz http://fftw.org/fftw-3.3.8.tar.gz
autoconfbuild --enable-single --enable-float --enable-sse --with-our-malloc --enable-avx --disable-mpi --enable-threads --with-combined-threads --disable-static --enable-shared
make clean
autoconfbuild --enable-type-prefix --with-our-malloc --enable-avx --disable-mpi --enable-threads --with-combined-threads --disable-static --enable-shared

src libxslt-1.1.43 tar.gz https://download.gnome.org/sources/libxslt/1.1/libxslt-1.1.43.tar.xz
LDFLAGS=" -lxml2"  \
autoconfbuild --with-python=no --with-libxml-prefix=$PREFIX --with-libxml-include-prefix=$PREFIX/include/libxml2 --with-libxml-libs-prefix=$PREFIX/lib

################################################################################
src raptor2-2.0.14 tar.gz http://download.librdf.org/source/raptor2-2.0.14.tar.gz
ed src/CMakeLists.txt << EOF
/raptor_parse.c
i
  raptor_escaped.c
  raptor_ntriples.c
.
wq
EOF
ed CMakeLists.txt << EOF
0i
set(CMAKE_SYSTEM_NAME Windows)
set(CMAKE_C_COMPILER ${XPREFIX}-gcc)
set(CMAKE_CXX_COMPILER ${XPREFIX}-c++)
set(CMAKE_RC_COMPILER ${XPREFIX}-windres)
.
wq
EOF

rm -rf build/
mkdir build && cd build
cmake \
	-DCMAKE_INSTALL_PREFIX=$PREFIX -DCMAKE_BUILD_TYPE=Release \
	-DCMAKE_SYSTEM_NAME=Windows -DBUILD_SHARED_LIBS=ON -DRAPTOR_WWW=OFF \
		..
make $MAKEFLAGS && make install

################################################################################
src LRDF-0.5.3-rg tar.gz https://github.com/x42/LRDF/archive/0.5.3-rg.tar.gz
sh ./autogen.sh --build=${HPREFIX}-linux --host=${XPREFIX}
autoconfbuild

ed $PREFIX/lib/pkgconfig/lrdf.pc << EOF
%s/-llrdf/-llrdf -lraptor2/
wq
EOF

################################################################################
src taglib-1.9.1 tar.gz http://taglib.github.io/releases/taglib-1.9.1.tar.gz
ed CMakeLists.txt << EOF
0i
set(CMAKE_SYSTEM_NAME Windows)
set(CMAKE_C_COMPILER ${XPREFIX}-gcc)
set(CMAKE_CXX_COMPILER ${XPREFIX}-c++)
set(CMAKE_RC_COMPILER ${XPREFIX}-windres)
.
wq
EOF
sed -i 's/\~ListPrivate/virtual ~ListPrivate/' taglib/toolkit/tlist.tcc
rm -rf build/
mkdir build && cd build
	cmake \
		-DCMAKE_INSTALL_PREFIX=$PREFIX -DCMAKE_BUILD_TYPE=Release \
		-DCMAKE_SYSTEM_NAME=Windows -DZLIB_ROOT=$PREFIX \
		..
make $MAKEFLAGS && make install

# windows target does not create .pc file...
cat > $PREFIX/lib/pkgconfig/taglib.pc << EOF
prefix=$PREFIX
exec_prefix=\${prefix}
libdir=\${exec_prefix}/lib
includedir=\${prefix}/include

Name: TagLib
Description: Audio meta-data library
Requires:
Version: 1.9.1
Libs: -L\${libdir}/lib -ltag
Cflags: -I\${includedir}/include/taglib
EOF

################################################################################
#git://liblo.git.sourceforge.net/gitroot/liblo/liblo
src liblo-0.28 tar.gz http://downloads.sourceforge.net/liblo/liblo-0.28.tar.gz
autoconfconf --enable-shared
ed src/Makefile << EOF
/noinst_PROGRAMS
.,+3d
wq
EOF
ed Makefile << EOF
%s/examples//
wq
EOF
make $MAKEFLAGS && make install

################################################################################
src boost_1_68_0 tar.bz2 http://sourceforge.net/projects/boost/files/boost/1.68.0/boost_1_68_0.tar.bz2
./bootstrap.sh --prefix=$PREFIX

echo "using gcc : ${MINGWVERS} : ${XPREFIX}-g++ :
<rc>${XPREFIX}-windres
<archiver>${XPREFIX}-ar
;" > user-config.jam

./b2 --prefix=$PREFIX \
	toolset=gcc \
	target-os=windows \
	architecture=x86 \
	address-model=$BOOST_ADDRESS_MODEL \
	variant=release \
	threading=multi \
	threadapi=win32 \
	link=shared \
	runtime-link=shared \
	cxxstd=11 \
	--with-exception \
	--with-regex \
	--with-atomic \
	--layout=tagged \
	--user-config=user-config.jam \
	$MAKEFLAGS install

if false; then
# silence mingw compiler warnings
sed -i 's/^#pragma intrinsic.*$//' ${PREFIX}/include/boost/thread/win32/thread_primitives.hpp
sed -i 's/__atomic_store_n((void\*\*/__atomic_store_n((void* volatile*/' ${PREFIX}/include/boost/thread/win32/interlocked_read.hpp
sed -i 's/__atomic_load_n((void\*\*/__atomic_load_n((void* volatile*/' ${PREFIX}/include/boost/thread/win32/interlocked_read.hpp
sed -i 's/__atomic_store_n((long/__atomic_store_n((volatile long/' ${PREFIX}/include/boost/thread/win32/interlocked_read.hpp
sed -i 's/__atomic_load_n((long/__atomic_load_n((volatile long/' ${PREFIX}/include/boost/thread/win32/interlocked_read.hpp
fi

# disale bcrypt
# see also win-stack-w64/include/boost/uuid/detail/random_provider_detect_platform.hpp
ed $PREFIX/include/boost/winapi/config.hpp << EOF
/#define BOOST_WINAPI_VERSION_WIN10
+1i
#define BOOST_UUID_RANDOM_PROVIDER_FORCE_WINCRYPT
.
wq
EOF

################################################################################
#download ladspa.h http://www.ladspa.org/ladspa_sdk/ladspa.h.txt
download ladspa.h http://community.ardour.org/files/ladspa.h
cp ${SRCDIR}/ladspa.h $PREFIX/include/ladspa.h
################################################################################

#src vamp-plugin-sdk-2.9.0 tar.gz https://code.soundsoftware.ac.uk/attachments/download/2588/vamp-plugin-sdk-2.9.0.tar.gz
src vamp-plugin-sdk-2.9.0 tar.gz http://ardour.org/files/deps/vamp-plugin-sdk-2.9.0.tar.gz
ed Makefile.in << EOF
%s/= ar/= ${XPREFIX}-ar/
%s/= ranlib/= ${XPREFIX}-ranlib/
%s/vamp-simple-host$/vamp-simple-host.exe/
%s/vamp-rdf-template-generator$/vamp-rdf-template-generator.exe/
wq
EOF
ed src/vamp-hostsdk/Window.h << EOF
/cstdlib
+1i
#ifndef M_PI
#  define M_PI 3.14159265358979323846
#endif
.
wq
EOF
MAKEFLAGS="sdk -j4" autoconfbuild
ed $PREFIX/lib/pkgconfig/vamp-hostsdk.pc << EOF
%s/-ldl//
wq
EOF

src rubberband-3.3.0 tar.bz2 https://breakfastquay.com/files/releases/rubberband-3.3.0.tar.bz2
cp $this_script_dir/waf ./waf
cp $this_script_dir/rb-wscript ./wscript
wafbuild

ed $PREFIX/lib/pkgconfig/rubberband.pc << EOF
%s/ -lrubberband/ -lrubberband -lfftw3/
wq
EOF
# fixup x-compile install
cp $PREFIX/bin/rubberband-2.dll $PREFIX/lib/librubberband.dll
mv $PREFIX/bin/librubberband.dll.a $PREFIX/lib/ || true

src mingw-libgnurx-2.5.1 tar.gz http://sourceforge.net/projects/mingw/files/Other/UserContributed/regex/mingw-regex-2.5.1/mingw-libgnurx-2.5.1-src.tar.gz
autoconfbuild

src aubio-0.3.2 tar.gz http://aubio.org/pub/aubio-0.3.2.tar.gz
ed Makefile.in << EOF
%s/examples / /
wq
EOF
autoconfbuild
ed $PREFIX/lib/pkgconfig/aubio.pc << EOF
%s/ -laubio/ -laubio -lfftw3f/
wq
EOF

################################################################################

src libwebsockets-4.3.0-13 tar.gz http://ardour.org/files/deps/libwebsockets-4.3.0-13.tar.gz
rm -rf build/
mkdir build && cd build
cmake -DLWS_WITH_SSL=OFF -DLWS_WITH_EXTERNAL_POLL=ON -DMINGW=ON \
	-DLWS_WITHOUT_TEST_SERVER=ON -DLWS_WITHOUT_TESTAPPS=ON -DDISABLE_WERROR=ON -DLWS_WITH_EVLIB_PLUGINS=OFF \
	-DCMAKE_SYSTEM_NAME=Windows -DCMAKE_C_COMPILER=`which ${XPREFIX}-gcc` -DCMAKE_CXX_COMPILER=`which ${XPREFIX}-g++` -DCMAKE_RC_COMPILER=`which ${XPREFIX}-windres` \
	-DCMAKE_C_FLAGS="-isystem ${PREFIX}/include ${STACKCFLAGS} -mstackrealign" \
	-DCMAKE_INSTALL_PREFIX=$PREFIX -DCMAKE_BUILD_TYPE=Release \
	..

make $MAKEFLAGS && make install

################################################################################
src libusb-1.0.30 tar.bz2 http://downloads.sourceforge.net/project/libusb/libusb-1.0/libusb-1.0.30/libusb-1.0.30.tar.bz2
MAKEFLAGS= \
	autoconfbuild

################################################################################
# alternative: https://github.com/chriskohlhoff/asio
rm -f ${PREFIX}/include/pa_asio.h ${PREFIX}/include/portaudio.h ${PREFIX}/include/asio.h
if test ! -d ${SRCDIR}/soundfind.git.reference; then
	git clone --mirror git://github.com/aardvarkk/soundfind.git ${SRCDIR}/soundfind.git.reference
fi
cd ${BUILDD}
#git clone --reference ${SRCDIR}/soundfind.git.reference --depth 1 git://github.com/aardvarkk/soundfind.git || true
git clone ${SRCDIR}/soundfind.git.reference soundfind || true

download pa_waves3.diff http://robin.linuxaudio.org/tmp/pa_waves3.diff
#src portaudio tgz http://portaudio.com/archives/pa_stable_v19_20140130.tgz
src portaudio-svn1963 tgz http://ardour.org/files/deps/portaudio-svn1963.tgz
patch -p1 < ${SRCDIR}/pa_waves3.diff
# build for winXP (no WASAPI)
autoconfconf --with-asiodir=${BUILDD}/soundfind/ASIOSDK2/ --with-winapi=asio,wmme --without-jack
ed Makefile << EOF
%s/-luuid//g
wq
EOF
make $MAKEFLAGS && make install
mv $PREFIX/bin/libportaudio-2.dll $PREFIX/bin/libportaudio-2.xp
make clean
# build for vista or newer (with WASAPI)
	ed configure << EOF
%s/mingw-include//
%s/_WIN32_WINNT=0x0501/_WIN32_WINNT=0x0600/
%s/WINVER=0x0501/WINVER=0x0600/
wq
EOF
autoconfconf --with-asiodir=${BUILDD}/soundfind/ASIOSDK2/ --with-winapi=asio,wmme,wasapi --without-jack
ed Makefile << EOF
%s/-luuid//g
wq
EOF
# mingw-w64 > 4.0 has functiondiscoverykeys_devpkey.h
ed src/hostapi/wasapi/pa_win_wasapi.c << EOF
/#undef INITGUID
.+1i
#else
  #include <avrt.h>
  #define COBJMACROS
  #include <audioclient.h>
  #include <endpointvolume.h>
  #define INITGUID
  #include <mmdeviceapi.h>
  #include <functiondiscoverykeys_devpkey.h>
  #include <functiondiscoverykeys.h>
.
wq
EOF

make $MAKEFLAGS && make install
cp include/pa_asio.h ${PREFIX}/include/
cp ${BUILDD}/soundfind/ASIOSDK2/common/asio.h ${PREFIX}/include/

src cppunit-1.13.2 tar.gz http://dev-www.libreoffice.org/src/cppunit-1.13.2.tar.gz
autoconfbuild

################################################################################
echo "*** STACK COMPLETE"
################################################################################
