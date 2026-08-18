cmake_minimum_required(VERSION 3.29)
project(BuyukListe VERSION 1.0.0 LANGUAGES Swift OBJC)

set(CMAKE_OSX_DEPLOYMENT_TARGET "14.0" CACHE STRING "Minimum macOS version" FORCE)
set(CMAKE_OSX_ARCHITECTURES "arm64" CACHE STRING "Supported architecture" FORCE)
set(CMAKE_Swift_LANGUAGE_VERSION 5.9)
set(CMAKE_XCODE_ATTRIBUTE_CODE_SIGNING_ALLOWED "NO")

set(VLC_ROOT "${CMAKE_SOURCE_DIR}/Vendor/VLC")
if(NOT EXISTS "${VLC_ROOT}/include/vlc/vlc.h" OR NOT EXISTS "${VLC_ROOT}/lib/libvlc.dylib")
  message(FATAL_ERROR "VLC SDK bulunamadi. Once scripts/fetch-vlc.sh calistirin.")
endif()

find_library(APPKIT_FRAMEWORK AppKit REQUIRED)
find_library(QUICKLOOK_FRAMEWORK QuickLook REQUIRED)
find_library(QUICKLOOK_THUMBNAILING_FRAMEWORK QuickLookThumbnailing REQUIRED)
find_library(UNIFORMTYPEIDENTIFIERS_FRAMEWORK UniformTypeIdentifiers REQUIRED)

add_library(VLCBridge STATIC
  Sources/VLCBridge/VLCBridge.m
  Sources/VLCBridge/VLCThumbnailer.m
)
target_include_directories(VLCBridge PUBLIC
  Sources/VLCBridge/include
  "${VLC_ROOT}/include"
)
target_link_libraries(VLCBridge PUBLIC
  "${VLC_ROOT}/lib/libvlc.dylib"
  ${APPKIT_FRAMEWORK}
)
set_target_properties(VLCBridge PROPERTIES
  XCODE_ATTRIBUTE_CLANG_ENABLE_MODULES YES
  XCODE_ATTRIBUTE_CLANG_ENABLE_OBJC_ARC YES
  XCODE_ATTRIBUTE_DEFINES_MODULE YES
)

add_library(MediaCore STATIC
  Sources/MediaCore/VideoPlayerViewController.swift
  Sources/MediaCore/VideoPreviewWindowController.swift
)
target_include_directories(MediaCore PUBLIC Sources/VLCBridge/include)
target_link_libraries(MediaCore PUBLIC VLCBridge ${APPKIT_FRAMEWORK})
set_target_properties(MediaCore PROPERTIES
  Swift_MODULE_NAME MediaCore
  XCODE_ATTRIBUTE_SWIFT_OBJC_BRIDGING_HEADER ""
  XCODE_ATTRIBUTE_LD_RUNPATH_SEARCH_PATHS "@loader_path/../Frameworks @loader_path/../../../../Frameworks"
)

add_executable(BuyukListe MACOSX_BUNDLE
  Sources/App/main.swift
  Sources/App/AppDelegate.swift
  Sources/App/FileItem.swift
  Sources/App/BrowserModel.swift
  Sources/App/ThumbnailService.swift
  Sources/App/BrowserTableView.swift
  Sources/App/BrowserViewController.swift
)
target_link_libraries(BuyukListe PRIVATE
  MediaCore
  ${APPKIT_FRAMEWORK}
  ${QUICKLOOK_FRAMEWORK}
  ${QUICKLOOK_THUMBNAILING_FRAMEWORK}
  ${UNIFORMTYPEIDENTIFIERS_FRAMEWORK}
)
set_target_properties(BuyukListe PROPERTIES
  MACOSX_BUNDLE_INFO_PLIST "${CMAKE_SOURCE_DIR}/Resources/App-Info.plist"
  MACOSX_BUNDLE_BUNDLE_NAME "Büyük Liste"
  MACOSX_BUNDLE_GUI_IDENTIFIER "local.oguztunc.BuyukListe"
  MACOSX_BUNDLE_SHORT_VERSION_STRING "1.0.0"
  MACOSX_BUNDLE_BUNDLE_VERSION "1"
  OUTPUT_NAME "BuyukListe"
  XCODE_ATTRIBUTE_PRODUCT_BUNDLE_IDENTIFIER "local.oguztunc.BuyukListe"
  XCODE_ATTRIBUTE_SWIFT_MODULE_NAME "BuyukListe"
  XCODE_ATTRIBUTE_LD_RUNPATH_SEARCH_PATHS "@executable_path/../Frameworks"
)

add_library(BuyukListePreview MODULE Sources/QuickLookPreview/PreviewViewController.swift)
target_link_libraries(BuyukListePreview PRIVATE MediaCore ${APPKIT_FRAMEWORK} ${QUICKLOOK_FRAMEWORK})
set_target_properties(BuyukListePreview PROPERTIES
  XCODE_PRODUCT_TYPE "com.apple.product-type.app-extension"
  BUNDLE TRUE
  BUNDLE_EXTENSION appex
  PREFIX ""
  OUTPUT_NAME "BuyukListePreview"
  MACOSX_BUNDLE_INFO_PLIST "${CMAKE_SOURCE_DIR}/Resources/Preview-Info.plist"
  XCODE_ATTRIBUTE_PRODUCT_BUNDLE_IDENTIFIER "local.oguztunc.BuyukListe.Preview"
  XCODE_ATTRIBUTE_SWIFT_MODULE_NAME "BuyukListePreview"
  XCODE_ATTRIBUTE_LD_RUNPATH_SEARCH_PATHS "@loader_path/../../../../Frameworks"
  XCODE_ATTRIBUTE_APPLICATION_EXTENSION_API_ONLY YES
)

add_library(BuyukListeThumbnail MODULE Sources/ThumbnailExtension/ThumbnailProvider.swift)
target_link_libraries(BuyukListeThumbnail PRIVATE
  VLCBridge
  ${APPKIT_FRAMEWORK}
  ${QUICKLOOK_THUMBNAILING_FRAMEWORK}
)
set_target_properties(BuyukListeThumbnail PROPERTIES
  XCODE_PRODUCT_TYPE "com.apple.product-type.app-extension"
  BUNDLE TRUE
  BUNDLE_EXTENSION appex
  PREFIX ""
  OUTPUT_NAME "BuyukListeThumbnail"
  MACOSX_BUNDLE_INFO_PLIST "${CMAKE_SOURCE_DIR}/Resources/Thumbnail-Info.plist"
  XCODE_ATTRIBUTE_PRODUCT_BUNDLE_IDENTIFIER "local.oguztunc.BuyukListe.Thumbnail"
  XCODE_ATTRIBUTE_SWIFT_MODULE_NAME "BuyukListeThumbnail"
  XCODE_ATTRIBUTE_LD_RUNPATH_SEARCH_PATHS "@loader_path/../../../../Frameworks"
  XCODE_ATTRIBUTE_APPLICATION_EXTENSION_API_ONLY YES
)

add_dependencies(BuyukListe BuyukListePreview BuyukListeThumbnail)

add_executable(VLCProbe Tests/VLCProbe.m)
target_include_directories(VLCProbe PRIVATE "${VLC_ROOT}/include")
target_link_libraries(VLCProbe PRIVATE "${VLC_ROOT}/lib/libvlc.dylib")
set_target_properties(VLCProbe PROPERTIES
  XCODE_ATTRIBUTE_LD_RUNPATH_SEARCH_PATHS "${VLC_ROOT}/lib"
  XCODE_ATTRIBUTE_CLANG_ENABLE_OBJC_ARC YES
)

add_custom_command(TARGET BuyukListe POST_BUILD
  COMMAND ${CMAKE_COMMAND} -E make_directory "$<TARGET_BUNDLE_DIR:BuyukListe>/Contents/PlugIns"
  COMMAND ${CMAKE_COMMAND} -E copy_directory "$<TARGET_BUNDLE_DIR:BuyukListePreview>" "$<TARGET_BUNDLE_DIR:BuyukListe>/Contents/PlugIns/BuyukListePreview.appex"
  COMMAND ${CMAKE_COMMAND} -E copy_directory "$<TARGET_BUNDLE_DIR:BuyukListeThumbnail>" "$<TARGET_BUNDLE_DIR:BuyukListe>/Contents/PlugIns/BuyukListeThumbnail.appex"
  COMMAND ${CMAKE_COMMAND} -E make_directory "$<TARGET_BUNDLE_DIR:BuyukListe>/Contents/Frameworks"
  COMMAND ${CMAKE_COMMAND} -E copy_if_different "${VLC_ROOT}/lib/libvlc.dylib" "$<TARGET_BUNDLE_DIR:BuyukListe>/Contents/Frameworks/libvlc.dylib"
  COMMAND ${CMAKE_COMMAND} -E copy_if_different "${VLC_ROOT}/lib/libvlccore.dylib" "$<TARGET_BUNDLE_DIR:BuyukListe>/Contents/Frameworks/libvlccore.dylib"
  COMMAND ${CMAKE_COMMAND} -E make_directory "$<TARGET_BUNDLE_DIR:BuyukListe>/Contents/Resources/vlc"
  COMMAND ${CMAKE_COMMAND} -E copy_directory "${VLC_ROOT}/plugins" "$<TARGET_BUNDLE_DIR:BuyukListe>/Contents/Resources/vlc/plugins"
  VERBATIM
)
