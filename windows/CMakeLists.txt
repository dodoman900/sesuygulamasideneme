# === AudioEngine (FFI) ===
add_library(audioengine SHARED
  ../native/audioengine/audioengine.cpp
)
target_include_directories(audioengine PRIVATE
  ${CMAKE_CURRENT_SOURCE_DIR}/../native/audioengine
  ${CMAKE_CURRENT_SOURCE_DIR}/../native/audioengine/third_party
)
# MinGW/MSC uyumu
if(MSVC)
  target_compile_options(audioengine PRIVATE /EHsc)
endif()
# Miniaudio tek header; extra link yok.
