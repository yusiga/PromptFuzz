#!/bin/bash

source ../common.sh

PROJECT_NAME=ffmpeg
STALIB_NAME=libavcodec.a
DYNLIB_NAME=libavcodec.so
DIR=$(pwd)

function download() {
	if [[ ! -z "${DOCKER_CONTAINER:-}" ]]; then
		apt-get update && apt-get install -y \
			make yasm nasm pkg-config autoconf automake libtool wget rsync
	fi

	cd $SRC
	if [ -x "$(command -v coscli)" ]; then
		coscli cp cos://sbd-testing-1251316161/bench_archive/LLM_FUZZ/archives/${PROJECT_NAME}.tar.gz ${PROJECT_NAME}.tar.gz
		tar -xvf ${PROJECT_NAME}.tar.gz && rm ${PROJECT_NAME}.tar.gz
	else
		git clone --depth 1 https://github.com/FFmpeg/FFmpeg.git
		mv FFmpeg ${PROJECT_NAME}
	fi
}

function build_lib() {
	cd $SRC/$PROJECT_NAME
	rm -rf build
	mkdir -p build
	cd build
	LIB_STORE_DIR=$SRC/$PROJECT_NAME/build

	save_flags
	export CFLAGS="-O2 -g"
	export CXXFLAGS="-O2 -g"

	../configure \
		--cc="$CC" --cxx="$CXX" \
		--prefix=$WORK/install \
		--disable-doc \
		--disable-programs \
		--enable-shared \
		--enable-static

	load_flags
	make -j$(nproc)
	make install

	# 复制所有 FFmpeg 静态库到 LIB_STORE_DIR
	cp $WORK/install/lib/libavcodec.a $LIB_STORE_DIR/ || true
	cp $WORK/install/lib/libavdevice.a $LIB_STORE_DIR/ || true
	cp $WORK/install/lib/libavfilter.a $LIB_STORE_DIR/ || true
	cp $WORK/install/lib/libavformat.a $LIB_STORE_DIR/ || true
	cp $WORK/install/lib/libavutil.a $LIB_STORE_DIR/ || true
	cp $WORK/install/lib/libswresample.a $LIB_STORE_DIR/ || true
	cp $WORK/install/lib/libswscale.a $LIB_STORE_DIR/ || true

	# 复制所有 FFmpeg 动态库到 LIB_STORE_DIR
	cp -P $WORK/install/lib/libavcodec.so* $LIB_STORE_DIR/ || true
	cp -P $WORK/install/lib/libavdevice.so* $LIB_STORE_DIR/ || true
	cp -P $WORK/install/lib/libavfilter.so* $LIB_STORE_DIR/ || true
	cp -P $WORK/install/lib/libavformat.so* $LIB_STORE_DIR/ || true
	cp -P $WORK/install/lib/libavutil.so* $LIB_STORE_DIR/ || true
	cp -P $WORK/install/lib/libswresample.so* $LIB_STORE_DIR/ || true
	cp -P $WORK/install/lib/libswscale.so* $LIB_STORE_DIR/ || true
}

function build_oss_fuzz() {
	cd $SRC/$PROJECT_NAME

	# # 检查 build 目录是否存在
	# if [ ! -f build/config.h ]; then
	# 	echo "Warning: config.h not found, skipping OSS-Fuzz build"
	# 	return 0
	# fi

	# # 构建解码器 fuzzers - 添加 -Ibuild 参数
	# for codec in AV_CODEC_ID_H264 AV_CODEC_ID_AAC AV_CODEC_ID_MP3; do
	# 	fuzzer_name=$(echo $codec | sed 's/AV_CODEC_ID_/ffmpeg_/' | tr '[:upper:]' '[:lower:]')_fuzzer
	# 	$CC $CFLAGS \
	# 	-I. -Ibuild \
	# 	-DFFMPEG_DECODER=$codec \
	# 	tools/target_dec_fuzzer.c -o $OUT/${fuzzer_name} \
	# 	$LIB_FUZZING_ENGINE \
	# 	-L$WORK/install/lib \
	# 	-lavcodec -lavutil -lswresample -lm -lz -lpthread || true
	# done

	# # 构建解复用器 fuzzer
	# if [ -f tools/target_dem_fuzzer.c ]; then
	# 	$CC $CFLAGS \
	# 	-I. -Ibuild \
	# 	tools/target_dem_fuzzer.c -o $OUT/ffmpeg_demuxer_fuzzer \
	# 	$LIB_FUZZING_ENGINE \
	# 	-L$WORK/install/lib \
	# 	-lavformat -lavcodec -lavutil -lswresample -lm -lz -lpthread || true
	# fi

	# # 构建比特流过滤器 fuzzer
	# if [ -f tools/target_bsf_fuzzer.c ]; then
	# 	$CC $CFLAGS \
	# 	-I. -Ibuild \
	# 	tools/target_bsf_fuzzer.c -o $OUT/ffmpeg_bsf_fuzzer \
	# 	$LIB_FUZZING_ENGINE \
	# 	-L$WORK/install/lib \
	# 	-lavcodec -lavutil -lm -lz -lpthread || true
	# fi

	# OSS-Fuzz fuzzer 需要特殊的构建配置才能正确链接
	# 跳过这些 fuzzer 不影响 PromptFuzz 的核心功能
	echo "Skipping OSS-Fuzz fuzzer build for FFmpeg"
	return 0
}

function copy_include() {
	mkdir -p $LIB_BUILD/include
	cp -r $WORK/install/include/libavcodec $LIB_BUILD/include/
    # cp -r $WORK/install/include/libavdevice $LIB_BUILD/include/
    # cp -r $WORK/install/include/libavfilter $LIB_BUILD/include/
	cp -r $WORK/install/include/libavformat $LIB_BUILD/include/
	cp -r $WORK/install/include/libavutil $LIB_BUILD/include/
	cp -r $WORK/install/include/libswresample $LIB_BUILD/include/
    cp -r $WORK/install/include/libswscale $LIB_BUILD/include/
}

function build_corpus() {
	mkdir -p ${LIB_BUILD}/corpus

	# Download seed corpus from OSS-Fuzz
	cd ${LIB_BUILD}/corpus

	# 使用 rsync 批量下载样本文件
	# 视频编解码器样本
	rsync -av --max-size=10M rsync://samples.ffmpeg.org/samples/V-codecs/h264/ ./h264/ || true
	rsync -av --max-size=10M rsync://samples.ffmpeg.org/samples/V-codecs/HEVC/ ./hevc/ || true
	rsync -av --max-size=10M rsync://samples.ffmpeg.org/samples/V-codecs/VP8/ ./vp8/ || true
	rsync -av --max-size=10M rsync://samples.ffmpeg.org/samples/V-codecs/VP9/ ./vp9/ || true

	# 音频编解码器样本
	rsync -av rsync://samples.ffmpeg.org/samples/A-codecs/AAC/ ./aac/ || true
	rsync -av rsync://samples.ffmpeg.org/samples/A-codecs/MP3/ ./mp3/ || true
	rsync -av rsync://samples.ffmpeg.org/samples/A-codecs/FLAC/ ./flac/ || true

	# 容器格式样本
	rsync -av --max-size=10M rsync://samples.ffmpeg.org/samples/avi/ ./avi/ || true
	rsync -av --max-size=10M rsync://samples.ffmpeg.org/samples/mkv/ ./mkv/ || true
}

function build_dict() {
	# Create fuzzing dictionary with common media format magic bytes
	cat >${LIB_BUILD}/fuzzer.dict <<'EOF'
# Common media format magic bytes
magic_mp4="\x00\x00\x00\x20\x66\x74\x79\x70"
magic_avi="RIFF"
magic_mkv="\x1A\x45\xDF\xA3"
magic_flv="FLV"
magic_mp3="\xFF\xFB"
magic_aac="\xFF\xF1"
magic_ogg="OggS"
magic_wav="RIFF"
magic_png="\x89PNG"
magic_jpeg="\xFF\xD8\xFF"
EOF
}

build_all
