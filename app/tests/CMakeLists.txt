# Never touches the system: package managers are replaced by fakebin/fake.
foreach(name units transactions pages features background)
    qt_add_executable(tst_${name} tst_${name}.cpp environment.h applicationtest.h)
    qt_add_resources(tst_${name} data PREFIX /athena BASE ../data FILES ../data/Athena.colors)
    qt_add_resources(tst_${name} icons PREFIX /athena BASE ../../data/icons FILES ../../data/icons/io.github.niruxx.Athena.svg)
    target_compile_definitions(tst_${name} PRIVATE FAKE_BIN="${CMAKE_CURRENT_SOURCE_DIR}/fakebin" NOTIFYRC="${CMAKE_CURRENT_SOURCE_DIR}/../data/athena.notifyrc")
    target_link_libraries(tst_${name} PRIVATE athena_app athena_appplugin Qt6::Test)
endforeach()
foreach(name units transactions features)
    add_test(NAME ${name} COMMAND tst_${name})
endforeach()
add_test(NAME nothingfound COMMAND tst_features nothingFound)
set_tests_properties(nothingfound PROPERTIES ENVIRONMENT "ATHENA_TEST_NOTHING=1")
# Without a display.
add_test(NAME version COMMAND ${CMAKE_COMMAND} -E env --unset=DISPLAY --unset=WAYLAND_DISPLAY --unset=QT_QPA_PLATFORM $<TARGET_FILE:athena> --version)
set_tests_properties(version PROPERTIES PASS_REGULAR_EXPRESSION "${ATHENA_VERSION}")
find_program(DBUS_RUN_SESSION dbus-run-session)
if(DBUS_RUN_SESSION)
    add_test(NAME background COMMAND ${DBUS_RUN_SESSION} -- $<TARGET_FILE:tst_background>)
else()
    message(WARNING "dbus-run-session is missing: the background test won't run")
endif()
foreach(part 0 1 2 3)
    add_test(NAME pages${part} COMMAND tst_pages)
    set_tests_properties(pages${part} PROPERTIES ENVIRONMENT "ATHENA_TEST_PARTS=4;ATHENA_TEST_PART=${part}")
endforeach()

# Not in ctest: it changes the system it runs on, so it refuses to run
# outside the containers system-test.sh starts.
qt_add_executable(tst_system EXCLUDE_FROM_ALL tst_system.cpp)
qt_add_resources(tst_system data PREFIX /athena BASE ../data FILES ../data/Athena.colors)
qt_add_resources(tst_system icons PREFIX /athena BASE ../../data/icons FILES ../../data/icons/io.github.niruxx.Athena.svg)
target_link_libraries(tst_system PRIVATE athena_app athena_appplugin Qt6::Test)

# Drives the application and saves pictures of it, for reviewing changes:
# see docs/qt-migration.md. Not a test.
qt_add_executable(athena_screenshots screenshots.cpp)
qt_add_resources(athena_screenshots data PREFIX /athena BASE ../data FILES ../data/Athena.colors)
qt_add_resources(athena_screenshots icons PREFIX /athena BASE ../../data/icons FILES ../../data/icons/io.github.niruxx.Athena.svg)
target_link_libraries(athena_screenshots PRIVATE athena_app athena_appplugin Qt6::Test)
