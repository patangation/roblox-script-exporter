import os
import sys
from pathlib import Path

import PySide6

if sys.platform == "win32":
    _qt_dll_directory = os.add_dll_directory(
        str(Path(PySide6.__file__).resolve().parent)
    )

from PySide6.QtCore import QUrl
from PySide6.QtGui import QIcon
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuickControls2 import QQuickStyle
from PySide6.QtWidgets import QApplication

from backend.controller import FrontendController


def main():
    if getattr(sys, "frozen", False):
        frontend_dir = Path(sys._MEIPASS) / "Roblox_Exporter_Frontend"
    else:
        frontend_dir = Path(__file__).resolve().parent
    app = QApplication(sys.argv)
    app.setApplicationName("Roblox Script Exporter")
    app.setWindowIcon(QIcon(str(frontend_dir / "logo.png")))
    QQuickStyle.setStyle("Fusion")

    controller = FrontendController()
    engine = QQmlApplicationEngine()
    engine.rootContext().setContextProperty("controller", controller)
    engine.load(QUrl.fromLocalFile(str(frontend_dir / "Main.qml")))
    if not engine.rootObjects():
        return 1

    return app.exec()


if __name__ == "__main__":
    sys.exit(main())


