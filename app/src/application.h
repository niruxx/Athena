// Setting up the application, the same way for athena and its tests.
#pragma once

class QQmlApplicationEngine;

namespace Application
{
// Before QApplication exists.
void prepare();
// After QApplication exists.
void setUp();
bool load(QQmlApplicationEngine &engine);
}
