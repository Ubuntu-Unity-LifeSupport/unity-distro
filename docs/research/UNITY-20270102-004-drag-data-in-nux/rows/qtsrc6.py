#!/usr/bin/python3
# qtsrc.py FILE X Y - guest: an ordinary Qt window; pressing and moving in it drags FILE out (text/uri-list). Prints what became of the drag
import sys
from PyQt6.QtCore import Qt, QMimeData, QUrl
from PyQt6.QtGui import QDrag
from PyQt6.QtWidgets import QApplication, QLabel
class W(QLabel):
    def mouseMoveEvent(self, e):
        if not e.buttons() & Qt.MouseButton.LeftButton: return
        d = QDrag(self); m = QMimeData(); m.setUrls([QUrl.fromLocalFile(sys.argv[1])]); d.setMimeData(m)
        print('qt drag of', sys.argv[1].split('/')[-1], 'ended with action', d.exec(Qt.DropAction.CopyAction), flush=True)
a = QApplication(sys.argv[:1]); w = W('drag me'); w.setWindowTitle('qtsrc'); w.setAlignment(Qt.AlignmentFlag.AlignCenter); w.resize(240, 160); w.move(int(sys.argv[2]), int(sys.argv[3])); w.show(); a.exec()
