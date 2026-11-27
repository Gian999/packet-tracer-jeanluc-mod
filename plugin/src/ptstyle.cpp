// ptstyle: plugin "genérico" de Qt que Packet Tracer carga con QT_QPA_GENERIC_PLUGINS=ptstyle (y QT_PLUGIN_PATH hacia la carpeta salida).
// Estiliza SOLO las tablas y listas (QTreeView/QTableView y su cabecera), widget por widget. Aplicar una hoja de estilos a toda la
// aplicación hace que Qt cambie cómo dibuja los botones e iconos de PT (medido: desaparecen los iconos de las barras), por eso no se hace.
// La hoja (ptstyle.qss, en la carpeta PTSTYLE_DIR) se recarga en caliente al guardarla.
#define NOMINMAX
#include <QGenericPlugin>
#include <QApplication>
#include <QWidget>
#include <QFile>
#include <QDir>
#include <QFileInfo>
#include <QFileSystemWatcher>
#include <QTimer>
#include <QTextStream>
#include <QDateTime>
#include <QEvent>
#include <QSet>
#include <QPointer>
#include <QGraphicsView>
#include <QWheelEvent>
#include <QScrollBar>
#include <QElapsedTimer>
#include <QAbstractScrollArea>
#include <QAbstractItemView>
#include <QHash>
#include <QGraphicsDropShadowEffect>
#include <QVariantAnimation>
#include <QColor>
#include <QToolTip>
#include <QAbstractButton>
#include <QLabel>
#include <QIcon>
#include <QImage>
#include <QPixmap>
#include <QPushButton>
#include <QScreen>
#include <QMenuBar>
#include <QMenu>
#include <QAction>
#include <QProcess>
#include <QNetworkAccessManager>
#include <QNetworkRequest>
#include <QNetworkReply>
#include <QJsonDocument>
#include <QJsonObject>
#include <QJsonArray>
#include <QVBoxLayout>
#include <QHBoxLayout>
#include <QButtonGroup>
#include <QComboBox>
#include <QCheckBox>
#include <QPlainTextEdit>
#include <QUrl>
#include <QProgressBar>
#include <QHeaderView>
#include <QTreeWidget>
#include <cmath>
#include <algorithm>
#include <windows.h>

static QString g_dir;          // carpeta con ptstyle.qss y ptstyle.log
static void logLine(const QString &s)
{
    QFile f(g_dir + "/ptstyle.log");
    if (f.open(QIODevice::Append | QIODevice::Text)) {
        QTextStream t(&f);
        t << QDateTime::currentDateTime().toString("HH:mm:ss.zzz") << " " << s << "\n";
    }
}

// ===================== panel nativo "Escenarios" (dentro de la ventana de PT) =====================
// Interfaz Qt que habla con el asistente local (app.py) por HTTP en 127.0.0.1. Si el asistente no está en marcha lo arranca oculto.
class EscPanel : public QWidget
{
    Q_OBJECT
public:
    EscPanel(QWidget *parent, const QString &script) : QWidget(parent, Qt::Tool | Qt::WindowTitleHint | Qt::WindowCloseButtonHint), script(script)
    {
        setWindowTitle(QStringLiteral("Escenarios de red"));
        setObjectName("ptstyle_panel_escenarios");
        setStyleSheet(QStringLiteral(
            "QWidget#ptstyle_panel_escenarios{background:#F4F7FA;}"
            "QLabel{color:#122030;} QLabel#t{font-weight:600;font-size:11pt;} QLabel#h{color:#566678;}"
            "QPushButton{background:#FFFFFF;color:#122030;border:1.5px solid #B7C6D5;border-radius:8px;padding:6px 10px;}"
            "QPushButton:hover{border-color:#0A6C88;} QPushButton:disabled{color:#8798AA;}"
            "QPushButton:checked{background:#D9EEF5;border:2px solid #0A6C88;font-weight:600;}"
            "QPushButton#ok{background:#0A6C88;color:#FFFFFF;border-color:#0A6C88;font-weight:600;}"
            "QProgressBar{background:#D5DCE5;border:0;border-radius:2px;} QProgressBar::chunk{background:#0A6C88;border-radius:2px;}" "QComboBox,QCheckBox{color:#122030;} QPlainTextEdit{background:#0F1720;color:#CFE3F4;border-radius:8px;font-family:Consolas;font-size:9pt;}"));
        auto *v = new QVBoxLayout(this); v->setContentsMargins(14, 12, 14, 12); v->setSpacing(8);
        estadoLbl = new QLabel(QStringLiteral("Conectando con el asistente…")); estadoLbl->setObjectName("h"); estadoLbl->setWordWrap(true); v->addWidget(estadoLbl);
        v->addWidget(titulo(QStringLiteral("1 · Enrutamiento")));
        rutBtns = fila(v, { "RIPv2", "Estático", "Estático + RIP" });
        v->addWidget(titulo(QStringLiteral("2 · Acceso remoto")));
        accBtns = fila(v, { "SSH", "Telnet", "Telnet + SSH" });
        alcance = new QComboBox; alcance->addItem(QStringLiteral("Solo R-NORTE (como pide la guía)"), "norte"); alcance->addItem(QStringLiteral("Los 4 routers"), "routers"); alcance->addItem(QStringLiteral("Los 8 equipos"), "todos");
        v->addWidget(alcance);
        auto *opt = new QHBoxLayout; autoChk = new QCheckBox(QStringLiteral("Aplicar al elegir")); autoChk->setChecked(true);
        blockChk = new QCheckBox(QStringLiteral("Bloqueo tras 3 fallos")); blockChk->setChecked(true);
        opt->addWidget(autoChk); opt->addWidget(blockChk); opt->addStretch(); v->addLayout(opt);
        auto *acc = new QHBoxLayout;
        bAplicar = new QPushButton(QStringLiteral("Aplicar")); bAplicar->setObjectName("ok");
        bVerif = new QPushButton(QStringLiteral("Verificar")); bGuardar = new QPushButton(QStringLiteral("Guardar variante")); bRest = new QPushButton(QStringLiteral("Restaurar base"));
        for (QPushButton *b : { bAplicar, bVerif, bGuardar, bRest }) { b->setAccessibleName(b->text()); acc->addWidget(b); }
        v->addLayout(acc);
        barra = new QProgressBar; barra->setRange(0, 0); barra->setTextVisible(false); barra->setFixedHeight(5); barra->hide(); v->addWidget(barra);
        log = new QPlainTextEdit; log->setReadOnly(true); log->setMinimumHeight(120); log->setMaximumBlockCount(300); v->addWidget(log);
        resize(470, 560);
        net = new QNetworkAccessManager(this);
        poll = new QTimer(this); poll->setInterval(500); connect(poll, &QTimer::timeout, this, &EscPanel::sondear);
        deb = new QTimer(this); deb->setSingleShot(true); deb->setInterval(700); connect(deb, &QTimer::timeout, this, &EscPanel::aplicarSiCambio);
        connect(rutBtns, &QButtonGroup::idClicked, this, [this](int) { programar(); });
        connect(accBtns, &QButtonGroup::idClicked, this, [this](int) { programar(); });
        connect(alcance, qOverload<int>(&QComboBox::currentIndexChanged), this, [this](int) { programar(); });
        connect(bAplicar, &QPushButton::clicked, this, [this]() { lanzar("/api/aplicar", cfg()); });
        connect(bVerif, &QPushButton::clicked, this, [this]() { lanzar("/api/verificar", QJsonObject()); });
        connect(bRest, &QPushButton::clicked, this, [this]() { lanzar("/api/restaurar", QJsonObject()); });
        connect(bGuardar, &QPushButton::clicked, this, [this]() {
            static const char *r[] = { "RIPv2", "Estatico", "Estatico+RIP" }, *a[] = { "SSH", "Telnet", "Telnet+SSH" };
            QString nom = QString("escenario_%1_%2").arg(r[rutBtns->checkedId()], a[accBtns->checkedId()]);
            if (accBtns->checkedId() != 0) nom += "_" + alcance->currentData().toString();
            lanzar("/api/guardar", QJsonObject{ { "nombre", nom + ".pkt" } });
        });
    }
    void abrir()
    {
        QWidget *p = parentWidget();
        if (p && !isVisible()) move(p->mapToGlobal(QPoint(p->width() - width() - 40, 120)));
        show(); raise(); activateWindow();
        if (!listo) conectar();
    }

private:
    QLabel *titulo(const QString &s) { auto *l = new QLabel(s); l->setObjectName("t"); return l; }
    QButtonGroup *fila(QVBoxLayout *v, const QStringList &txt)
    {
        auto *h = new QHBoxLayout; auto *g = new QButtonGroup(this); g->setExclusive(true);
        for (int i = 0; i < txt.size(); ++i) { auto *b = new QPushButton(txt[i]); b->setCheckable(true); b->setAccessibleName(txt[i]); g->addButton(b, i); h->addWidget(b); }
        g->button(0)->setChecked(true); v->addLayout(h); return g;
    }
    QJsonObject cfg() const
    {
        static const char *r[] = { "rip", "static", "both" }, *a[] = { "ssh", "telnet", "ambos" };
        return QJsonObject{ { "enrutamiento", r[rutBtns->checkedId()] }, { "acceso", a[accBtns->checkedId()] }, { "alcance", alcance->currentData().toString() },
                            { "blockfor", blockChk->isChecked() }, { "simulacion", false } };
    }
    void escribir(const QString &kind, const QString &dev, const QString &msg)
    {
        const QString col = kind == "error" ? "#FFA39B" : kind == "ok" ? "#7EE0A3" : kind == "step" ? "#FFFFFF" : "#CFE3F4";
        log->appendHtml(QString("<span style='color:%1'>%2%3</span>").arg(col, dev.isEmpty() ? QString() : "[" + dev.toHtmlEscaped() + "] ", msg.toHtmlEscaped()));
    }
    void bloquear(bool b) { for (QPushButton *x : { bAplicar, bVerif, bGuardar, bRest }) x->setEnabled(!b); barra->setVisible(b); }
    bool leerServidor()
    {
        QFile f(QFileInfo(script).absolutePath() + "/servidor.json");
        if (!f.open(QIODevice::ReadOnly)) return false;
        const QJsonObject o = QJsonDocument::fromJson(f.readAll()).object();
        if (!o.contains("port")) return false;
        base = QString("http://127.0.0.1:%1").arg(o["port"].toInt()); token = o["token"].toString(); return true;
    }
    template <typename F> void pedir(const QString &metodo, const QString &ruta, const QJsonObject &cuerpo, F cb)
    {
        QNetworkRequest rq(QUrl(base + ruta)); rq.setRawHeader("X-Token", token.toUtf8()); rq.setTransferTimeout(8000);
        QNetworkReply *rp;
        if (metodo == "POST") { rq.setHeader(QNetworkRequest::ContentTypeHeader, "application/json"); rp = net->post(rq, QJsonDocument(cuerpo).toJson(QJsonDocument::Compact)); }
        else rp = net->get(rq);
        connect(rp, &QNetworkReply::finished, this, [rp, cb]() { const bool ok = rp->error() == QNetworkReply::NoError; const QJsonObject o = QJsonDocument::fromJson(rp->readAll()).object(); rp->deleteLater(); cb(ok, o); });
    }
    void conectar()
    {
        if (leerServidor()) {
            pedir("GET", "/api/estado", QJsonObject(), [this](bool ok, const QJsonObject &) { if (ok) alistado(); else arrancar(); });
        } else arrancar();
    }
    void arrancar()
    {
        estadoLbl->setText(QStringLiteral("Iniciando el asistente en segundo plano (unos segundos)…"));
        QFile::remove(QFileInfo(script).absolutePath() + "/servidor.json");
        QProcess::startDetached(QStringLiteral("powershell.exe"), { "-NoProfile", "-WindowStyle", "Hidden", "-ExecutionPolicy", "Bypass", "-File", script, "-SinNavegador" });
        intentos = 0;
        auto *t = new QTimer(this); t->setInterval(1000);
        connect(t, &QTimer::timeout, this, [this, t]() {
            if (++intentos > 60) { t->stop(); t->deleteLater(); estadoLbl->setText(QStringLiteral("No se pudo iniciar el asistente. Abre escenarios\\LanzarEscenarios.ps1 a mano.")); return; }
            if (!leerServidor()) return;
            pedir("GET", "/api/estado", QJsonObject(), [this, t](bool ok, const QJsonObject &) { if (ok && t->isActive()) { t->stop(); t->deleteLater(); alistado(); } });
        });
        t->start();
    }
    void alistado() { listo = true; estadoLbl->setText(QStringLiteral("Asistente conectado. Leyendo la red…")); lanzar("/api/leer", QJsonObject()); }
    void lanzar(const QString &ruta, const QJsonObject &cuerpo)
    {
        if (ocupado || !listo) return;
        ocupado = true; desde = 0; log->clear(); bloquear(true);
        if (ruta.endsWith("aplicar") || ruta.endsWith("restaurar")) estadoLbl->setText(QStringLiteral("Aplicando el escenario a los equipos… (unos 20 s; el dibujo no cambia, cambian las rutas y el acceso)"));
        else if (ruta.endsWith("verificar")) estadoLbl->setText(QStringLiteral("Verificando equipos y conectividad… (~1 min)"));
        else if (ruta.endsWith("guardar")) estadoLbl->setText(QStringLiteral("Guardando la variante…"));
        pedir("POST", ruta, cuerpo, [this](bool ok, const QJsonObject &o) {
            if (!ok) { ocupado = false; bloquear(false); listo = false; estadoLbl->setText(QStringLiteral("El asistente dejó de responder; reconectando…")); conectar(); return; }
            if (!o["iniciado"].toBool()) { ocupado = false; bloquear(false); escribir("error", "", "No se pudo iniciar la tarea (¿ya hay otra en curso?)."); return; }
            poll->start();
        });
    }
    void sondear()
    {
        if (sondeando) return; sondeando = true;
        pedir("GET", QString("/api/job?desde=%1").arg(desde), QJsonObject(), [this](bool ok, const QJsonObject &j) {
            sondeando = false;
            if (!ok) return;
            desde = j["next"].toInt();
            for (const QJsonValue &v : j["log"].toArray()) { const QJsonObject l = v.toObject(); escribir(l["kind"].toString(), l["device"].toString(), l["msg"].toString()); }
            if (j["running"].toBool()) return;
            poll->stop(); ocupado = false; bloquear(false);
            alTerminar(j["name"].toString(), j["result"].toObject());
        });
    }
    void alTerminar(const QString &nombre, const QJsonObject &res)
    {
        if (nombre == "leer" && res.contains("estado")) {
            const QJsonObject e = res["estado"].toObject();
            static const QStringList r = { "rip", "static", "both" }, a = { "ssh", "telnet", "ambos" };
            QSignalBlocker b1(rutBtns), b2(accBtns), b3(alcance);
            rutBtns->button(std::max(0, int(r.indexOf(e["enrutamiento"].toString()))))->setChecked(true);
            accBtns->button(std::max(0, int(a.indexOf(e["acceso"].toString()))))->setChecked(true);
            alcance->setCurrentIndex(std::max(0, alcance->findData(e["alcance"].toString())));
            actual = e; pintarActual();
        } else if (nombre == "aplicar" && res["ok"].toBool()) {
            actual = cfg(); pintarActual(); estadoLbl->setText(estadoLbl->text() + QStringLiteral("  ✔ aplicado (nota actualizada en la pizarra)"));
        } else if (nombre == "verificar") {
            int ok = 0, mal = 0; for (const QJsonValue &c : res["checks"].toArray()) (c.toObject()["ok"].toBool() ? ok : mal)++;
            estadoLbl->setText(QString("Verificación: %1 correctos, %2 con problemas.").arg(ok).arg(mal));
        }
        if (pendiente) { pendiente = false; programar(); }
    }
    void pintarActual()
    {
        static const QMap<QString, QString> R = { { "rip", "RIPv2" }, { "static", "Estático" }, { "both", "Estático + RIP" } }, A = { { "ssh", "SSH" }, { "telnet", "Telnet" }, { "ambos", "Telnet + SSH" } };
        estadoLbl->setText(QString("En Packet Tracer ahora: %1 · %2").arg(R.value(actual["enrutamiento"].toString()), A.value(actual["acceso"].toString())));
    }
    void programar() { if (autoChk->isChecked() && listo) deb->start(); }
    void aplicarSiCambio()
    {
        const QJsonObject c = cfg();
        const bool igual = c["enrutamiento"] == actual["enrutamiento"] && c["acceso"] == actual["acceso"] && (c["acceso"].toString() == "ssh" || c["alcance"] == actual["alcance"]);
        if (igual) return;
        if (ocupado) { pendiente = true; return; }
        lanzar("/api/aplicar", c);
    }

    QString script, base, token; QJsonObject actual;
    QNetworkAccessManager *net = nullptr; QTimer *poll = nullptr, *deb = nullptr;
    QLabel *estadoLbl = nullptr; QButtonGroup *rutBtns = nullptr, *accBtns = nullptr; QComboBox *alcance = nullptr;
    QProgressBar *barra = nullptr; QCheckBox *autoChk = nullptr, *blockChk = nullptr; QPushButton *bAplicar = nullptr, *bVerif = nullptr, *bGuardar = nullptr, *bRest = nullptr;
    QPlainTextEdit *log = nullptr;
    bool listo = false, ocupado = false, pendiente = false, sondeando = false; int desde = 0, intentos = 0;
};
class Styler : public QObject
{
    Q_OBJECT
public:
    Styler() { }
    QString qssPath() const { return g_dir + "/ptstyle.qss"; }
    QString qss() const { return css; }

    // ---------------- zoom suave ----------------
    // Medido dentro del proceso: el espacio de trabajo es un QGraphicsView y cada Ctrl+rueda cambia su transformación de golpe
    // (1 -> 1.25, 0.9375 -> 1, ...). Se deja que PT aplique el paso, se devuelve la vista al estado anterior y se anima hasta el nuevo
    // (escala geométrica, scroll lineal) a ~144 Hz. El estado final es exactamente el que calculó PT.
    struct ViewState { QTransform t; int hs = 0, vs = 0; };
    static QGraphicsView *viewOf(QObject *o)
    {
        for (QObject *p = o; p; p = p->parent())
            if (auto *v = qobject_cast<QGraphicsView *>(p)) return v;
        return nullptr;
    }
    static bool underLogicalWorkspace(QObject *o)
    {
        for (QObject *p = o; p; p = p->parent())
            if (p->inherits("CLogicalWorkspace")) return true;
        return false;
    }
    static ViewState capture(QGraphicsView *v)
    {
        ViewState s; s.t = v->transform(); s.hs = v->horizontalScrollBar()->value(); s.vs = v->verticalScrollBar()->value(); return s;
    }
    static void apply(QGraphicsView *v, const QTransform &t, int hs, int vs)
    {
        const auto anchor = v->transformationAnchor();
        v->setTransformationAnchor(QGraphicsView::NoAnchor);
        v->setTransform(t);
        v->horizontalScrollBar()->setValue(hs);
        v->verticalScrollBar()->setValue(vs);
        v->setTransformationAnchor(anchor);
    }
    void finishZoom()
    {
        if (!zoomTimer || !zoomTimer->isActive()) return;
        zoomTimer->stop();
        if (zoomView) apply(zoomView, zoomTo.t, zoomTo.hs, zoomTo.vs);   // salta al estado final que calculó PT
    }
    void zoomTick()
    {
        if (!zoomView) { zoomTimer->stop(); return; }
        double p = std::min(1.0, zoomClock.nsecsElapsed() / (zoomMs * 1.0e6));
        const double e = 1.0 - std::pow(1.0 - p, 3.0);                    // ease-out cúbico
        if (p >= 1.0) { zoomTimer->stop(); apply(zoomView, zoomTo.t, zoomTo.hs, zoomTo.vs); return; }
        const double s0 = zoomFrom.t.m11(), s1 = zoomTo.t.m11();
        const double s = s0 * std::pow(s1 / s0, e);
        QTransform t = zoomFrom.t;
        t.setMatrix(s, t.m12(), t.m13(), t.m21(), s, t.m23(), t.dx(), t.dy(), t.m33());
        apply(zoomView, t, int(std::lround(zoomFrom.hs + (zoomTo.hs - zoomFrom.hs) * e)), int(std::lround(zoomFrom.vs + (zoomTo.vs - zoomFrom.vs) * e)));
    }
    bool handleZoomWheel(QObject *o, QWheelEvent *we)
    {
        QGraphicsView *v = viewOf(o);
        if (!v || !underLogicalWorkspace(o) || we->angleDelta().y() == 0) return false;
        if (!zoomTimer) {
            zoomTimer = new QTimer(this); zoomTimer->setTimerType(Qt::PreciseTimer); zoomTimer->setInterval(6);
            connect(zoomTimer, &QTimer::timeout, this, &Styler::zoomTick);
        }
        finishZoom();                                   // si había una animación en curso, PT debe partir de su estado real
        const ViewState before = capture(v);
        inWheel = true; QCoreApplication::sendEvent(o, we); inWheel = false;   // PT aplica su paso, de golpe
        const ViewState after = capture(v);
        if (std::abs(after.t.m11() - before.t.m11()) < 1e-6) return true;       // límite de zoom: nada que animar
        apply(v, before.t, before.hs, before.vs);                                // se oculta el salto: vuelve al estado anterior
        zoomView = v; zoomFrom = before; zoomTo = after; zoomClock.start(); zoomTimer->start();
        return true;
    }
    // ---------------- scroll suave (vertical, horizontal, Shift+rueda y touchpad) ----------------
    // Cada giro de rueda mueve el objetivo de la barra de desplazamiento y un temporizador de ~144 Hz la acerca con frenado exponencial.
    // El rango de la propia barra limita el recorrido (nunca se pasa del primer ni del último elemento). Si un área no tiene recorrido
    // vertical pero sí horizontal (la lista de modelos de dispositivos), la rueda vertical se convierte en horizontal.
    struct Axis { double cur = 0, target = 0; int last = 0; bool active = false; };
    struct AreaState { Axis h, v; };
    bool handleScrollWheel(QObject *o, QWheelEvent *we)
    {
        auto *area = qobject_cast<QAbstractScrollArea *>(o->parent());
        if (!area || area->viewport() != o) return false;
        if (auto *iv = qobject_cast<QAbstractItemView *>(area))
            if (iv->verticalScrollMode() == QAbstractItemView::ScrollPerItem) return false;      // listas por elemento: se dejan como están
        QScrollBar *vb = area->verticalScrollBar(), *hb = area->horizontalScrollBar();
        const QPoint ad = we->angleDelta(), pd = we->pixelDelta();
        double dx = 0, dy = 0;
        if (!pd.isNull()) { dx = pd.x(); dy = pd.y(); }                                           // touchpad: ya viene en píxeles
        else {
            const int lines = QApplication::wheelScrollLines();
            dx = ad.x() / 120.0 * std::max(1, hb->singleStep()) * lines;
            dy = ad.y() / 120.0 * std::max(1, vb->singleStep()) * lines;
        }
        if (we->modifiers() & Qt::ShiftModifier) std::swap(dx, dy);
        const bool vRange = vb->maximum() > vb->minimum(), hRange = hb->maximum() > hb->minimum();
        if (!vRange && hRange && dx == 0) { dx = dy; dy = 0; }
        const bool useV = dy != 0 && vRange, useH = dx != 0 && hRange;
        if (!useV && !useH) return false;
        auto it = scrolls.find(area);
        if (it == scrolls.end()) {
            it = scrolls.insert(area, AreaState());
            connect(area, &QObject::destroyed, this, [this](QObject *a) { scrolls.remove(static_cast<QAbstractScrollArea *>(a)); });
        }
        auto feed = [](Axis &ax, QScrollBar *sb, double d) {
            if (!ax.active || std::abs(sb->value() - ax.last) > 2) { ax.cur = sb->value(); ax.target = sb->value(); }   // si el usuario movió la barra, se resincroniza
            ax.target = std::min<double>(sb->maximum(), std::max<double>(sb->minimum(), ax.target - d));
            ax.active = true;
        };
        if (useV) feed(it->v, vb, dy);
        if (useH) feed(it->h, hb, dx);
        if (!scrollTimer) {
            scrollTimer = new QTimer(this); scrollTimer->setTimerType(Qt::PreciseTimer); scrollTimer->setInterval(6);
            connect(scrollTimer, &QTimer::timeout, this, &Styler::scrollTick);
        }
        if (!scrollTimer->isActive()) { scrollClock.start(); scrollTimer->start(); }
        return true;
    }
    void scrollTick()
    {
        const double dtMs = std::min(40.0, scrollClock.restart() * 1.0);
        const double k = 1.0 - std::exp(-dtMs / scrollTauMs);
        bool any = false;
        for (auto it = scrolls.begin(); it != scrolls.end(); ++it) {
            QAbstractScrollArea *area = it.key();
            auto step = [&](Axis &ax, QScrollBar *sb) {
                if (!ax.active) return;
                const double diff = ax.target - ax.cur;
                if (std::abs(diff) < 0.6) { ax.cur = ax.target; ax.active = false; }
                else { ax.cur += diff * k; any = true; }
                sb->setValue(int(std::lround(ax.cur))); ax.last = sb->value();
            };
            step(it->v, area->verticalScrollBar());
            step(it->h, area->horizontalScrollBar());
        }
        if (!any) scrollTimer->stop();
    }
    // ---------------- brillo al pasar el cursor por los botones de la paleta (CDeviceButton) ----------------
    void hoverGlow(QWidget *w, bool enter)
    {
        auto *eff = qobject_cast<QGraphicsDropShadowEffect *>(w->graphicsEffect());
        if (!eff) {
            if (!enter) return;
            eff = new QGraphicsDropShadowEffect(w);
            eff->setOffset(0, 0); eff->setColor(QColor(10, 123, 155, 215)); eff->setBlurRadius(0);
            w->setGraphicsEffect(eff);
        }
        if (auto *old = eff->findChild<QVariantAnimation *>()) old->stop();
        auto *an = new QVariantAnimation(eff);
        an->setDuration(enter ? 140 : 200);
        an->setEasingCurve(QEasingCurve::OutCubic);
        an->setStartValue(eff->blurRadius());
        an->setEndValue(enter ? 20.0 : 0.0);
        connect(an, &QVariantAnimation::valueChanged, eff, [eff](const QVariant &v) { eff->setBlurRadius(v.toDouble()); });
        QPointer<QWidget> pw(w);
        connect(an, &QVariantAnimation::finished, eff, [pw, enter]() { if (!enter && pw) pw->setGraphicsEffect(nullptr); });
        an->start(QAbstractAnimation::DeleteWhenStopped);
    }
    // ---------------- nitidez de la paleta inferior ----------------
    // Medido: PT reduce cada PNG de 128 px a 45x45 px LÓGICOS y luego Qt lo estira a 56 px físicos (escala 1.25): dos remuestreos, de ahí el blur.
    // Aquí se identifica el PNG original de cada botón comparando contenido (nombre de archivo y objectName no coinciden) y se rehace el icono
    // a su resolución física exacta, con un solo remuestreo desde la imagen original.
    struct SrcImg { QString name; QImage img; QHash<int, QImage> sig; };
    QList<SrcImg> srcImgs; bool srcLoaded = false; int sharpOk = 0, sharpMiss = 0;
    void loadSrcImgs()
    {
        srcLoaded = true;
        QDir dir(QCoreApplication::applicationDirPath() + "/../art/ComponentBox");
        for (const QString &fn : dir.entryList(QStringList() << "*.png", QDir::Files)) {
            QImage im(dir.filePath(fn));
            if (im.isNull() || im.width() < 60) continue;                                   // solo las de 128 px (modelos y categorías)
            SrcImg s; s.name = fn; s.img = im.convertToFormat(QImage::Format_ARGB32_Premultiplied); srcImgs.append(s);
        }
        logLine(QString("nitidez: %1 imágenes originales de la paleta cargadas desde %2").arg(srcImgs.size()).arg(dir.absolutePath()));
    }
    const QImage &sigOf(SrcImg &s, int sz)
    {
        auto it = s.sig.find(sz);
        if (it == s.sig.end()) it = s.sig.insert(sz, s.img.scaled(sz, sz, Qt::KeepAspectRatio, Qt::SmoothTransformation).convertToFormat(QImage::Format_ARGB32_Premultiplied));
        return it.value();
    }
    static double meanDiff(const QImage &a, const QImage &b)
    {
        if (a.size() != b.size()) return 1e9;
        double sum = 0; const int n = a.width() * a.height() * 4;
        for (int y = 0; y < a.height(); ++y) {
            const uchar *pa = a.constScanLine(y), *pb = b.constScanLine(y);
            for (int x = 0; x < a.width() * 4; ++x) sum += std::abs(int(pa[x]) - int(pb[x]));
        }
        return sum / double(n / a.height()) / a.height();
    }
    void sharpenPaletteButton(QPushButton *b)
    {
        if (b->property("ptsharp").toBool()) return;
        b->setProperty("ptsharp", true);
        const QIcon old = b->icon(); if (old.isNull()) return;
        const QList<QSize> sizes = old.availableSizes(); if (sizes.isEmpty()) return;
        const int sz = sizes.first().width(); const qreal dpr = b->devicePixelRatioF();
        if (dpr <= 1.01) return;                                                            // a escala 1.0 el icono ya es exacto
        if (!srcLoaded) loadSrcImgs();
        QIcon nuevo; bool alguno = false;
        for (QIcon::State st : { QIcon::Off, QIcon::On }) {
            const QImage cur = old.pixmap(QSize(sz, sz), QIcon::Normal, st).toImage().convertToFormat(QImage::Format_ARGB32_Premultiplied);
            if (cur.isNull() || cur.size() != QSize(sz, sz)) continue;
            double best = 1e9, second = 1e9; int bi = -1;
            for (int i = 0; i < srcImgs.size(); ++i) {
                const double d = meanDiff(cur, sigOf(srcImgs[i], sz));
                if (d < best) { second = best; best = d; bi = i; } else if (d < second) second = d;
            }
            if (bi < 0 || best > 14.0) continue;                                             // sin coincidencia fiable: se deja como está
            const int phys = int(std::lround(sz * dpr));
            QPixmap pm = QPixmap::fromImage(srcImgs[bi].img.scaled(phys, phys, Qt::KeepAspectRatio, Qt::SmoothTransformation));
            pm.setDevicePixelRatio(double(phys) / sz);
            nuevo.addPixmap(pm, QIcon::Normal, st); alguno = true;
        }
        if (alguno) { b->setIcon(nuevo); ++sharpOk; if (sharpOk <= 3 || sharpOk % 40 == 0) logLine(QString("nitidez: %1 rehecho (%2 ok, %3 sin coincidencia)").arg(b->objectName()).arg(sharpOk).arg(sharpMiss)); }
        else { ++sharpMiss; if (sharpMiss <= 5) logLine("nitidez: sin coincidencia para " + b->objectName()); }
    }
    bool eventFilter(QObject *o, QEvent *e) override
    {
        if (e->type() == QEvent::Wheel && !inWheel) {
            auto *we = static_cast<QWheelEvent *>(e);
            if ((we->modifiers() & Qt::ControlModifier) && zoomEnabled && handleZoomWheel(o, we)) return true;
            if (!(we->modifiers() & Qt::ControlModifier) && scrollEnabled && handleScrollWheel(o, we)) return true;
        }
        if ((e->type() == QEvent::Enter || e->type() == QEvent::Leave) && hoverEnabled && o->inherits("CDeviceButton"))
            hoverGlow(static_cast<QWidget *>(o), e->type() == QEvent::Enter);
        if (e->type() == QEvent::Show && sharpEnabled && o->inherits("CDeviceButton"))
            if (auto *pb = qobject_cast<QPushButton *>(o)) sharpenPaletteButton(pb);
        if (e->type() == QEvent::Polish || e->type() == QEvent::Show) {
            if (auto *w = qobject_cast<QWidget *>(o)) maybeStyle(w);
        }
        return false;
    }
public slots:
    void start()
    {
        if (!qobject_cast<QApplication *>(QCoreApplication::instance())) { QTimer::singleShot(300, this, &Styler::start); return; }
        loadCss();
        qApp->installEventFilter(this);
        // widgets que ya existían antes de instalar el filtro
        for (QWidget *w : QApplication::allWidgets()) maybeStyle(w);
        watcher = new QFileSystemWatcher(this);
        watcher->addPath(qssPath());
        connect(watcher, &QFileSystemWatcher::fileChanged, this, [this](const QString &) {
            QTimer::singleShot(120, this, [this]() {
                if (!watcher->files().contains(qssPath())) watcher->addPath(qssPath());
                loadCss();
                for (const QPointer<QWidget> &w : styled) if (w) w->setStyleSheet(css);
                logLine(QString("hoja recargada (%1 widgets estilizados)").arg(styled.size()));
            });
        });
        logLine("listo: filtro de eventos instalado");
        // menú "Escenarios" dentro de la barra de menús de PT: abre el asistente (estático / RIPv2, SSH / Telnet)
        QTimer::singleShot(2500, this, [this]() {
            const QString script = qEnvironmentVariable("PTSTYLE_ESCENARIOS");
            if (script.isEmpty() || !QFileInfo::exists(script)) { logLine("menú Escenarios: sin PTSTYLE_ESCENARIOS, no se añade"); return; }
            for (QWidget *w : QApplication::allWidgets()) {
                auto *mb = qobject_cast<QMenuBar *>(w);
                if (!mb || !mb->isVisible() || mb->window()->width() < 800) continue;
                QMenu *m = nullptr;
                for (QAction *ac : mb->actions()) if (ac->menu() && ac->text().remove('&').trimmed() == QLatin1String("Window")) { m = ac->menu(); break; }
                if (!m) { logLine("menú Escenarios: no se encontró el menú Window"); return; }
                // PT vuelve a construir este menú cada vez que se abre: se añade la entrada en aboutToShow, después de su propio código
                auto addEntry = [m, script]() {
                    for (QAction *ac : m->actions()) if (ac->objectName() == QLatin1String("ptstyle_escenarios")) return;
                    m->addSeparator();
                    QAction *a = m->addAction(QStringLiteral("Asistente de escenarios (estático / RIPv2 · SSH / Telnet)…"));
                    a->setObjectName(QStringLiteral("ptstyle_escenarios"));
                    QObject::connect(a, &QAction::triggered, m, [script, m]() {
                        static QPointer<EscPanel> panel;
                        if (!panel) panel = new EscPanel(m->window(), script);
                        panel->abrir();
                        logLine("menú Escenarios: panel nativo abierto");
                    });
                };
                addEntry();
                connect(m, &QMenu::aboutToShow, this, addEntry);                logLine("menú Escenarios: entrada añadida al menú Window");
                return;
            }            logLine("menú Escenarios: no se encontró la barra de menús");
        });        // análisis de espacio (PTSTYLE_GEOM=1): pantalla útil, ventana y reparto de alturas
        if (qEnvironmentVariableIntValue("PTSTYLE_GEOM") == 1) QTimer::singleShot(7000, this, []() {
            QScreen *sc = QGuiApplication::primaryScreen();
            logLine(QString("GEOM pantalla: tam=%1x%2 util=%3x%4 dpr=%5").arg(sc->size().width()).arg(sc->size().height()).arg(sc->availableGeometry().width()).arg(sc->availableGeometry().height()).arg(sc->devicePixelRatio()));
            for (QWidget *w : QApplication::topLevelWidgets()) {
                if (!w->isVisible() || w->width() < 800) continue;
                logLine(QString("GEOM ventana %1: marco=%2x%3 cliente=%4x%5 minHint=%6x%7 maximizada=%8").arg(w->metaObject()->className()).arg(w->frameGeometry().width()).arg(w->frameGeometry().height()).arg(w->width()).arg(w->height()).arg(w->minimumSizeHint().width()).arg(w->minimumSizeHint().height()).arg(w->isMaximized()));
            }
            const char *clases[] = { "CLogicalWorkspace", "CNetworkComponentBox", "CDeviceTypesBox", "CDeviceSpecificBox", "CUserCreatedPDU", "CViewArea_Window", "CWorkspace" };
            for (const char *c : clases)
                for (QWidget *w : QApplication::allWidgets())
                    if (w->inherits(c) && w->isVisible() && !qstrcmp(w->metaObject()->className(), c)) {
                        logLine(QString("GEOM %1: %2x%3 minHint=%4x%5 pos=%6,%7").arg(c).arg(w->width()).arg(w->height()).arg(w->minimumSizeHint().width()).arg(w->minimumSizeHint().height()).arg(w->mapToGlobal(QPoint(0, 0)).x()).arg(w->mapToGlobal(QPoint(0, 0)).y()));
                        break;
                    }
            for (QWidget *w : QApplication::allWidgets())
                if (auto *tw = qobject_cast<QTreeWidget *>(w)) if (tw->isVisible() && tw->accessibleName() == "List of user packets") {
                    int tot = 0; for (int i = 0; i < tw->header()->count(); ++i) tot += tw->header()->sectionSize(i);
                    logLine(QString("GEOM tabla PDU: vista=%1x%2 columnas=%3 anchoTotalColumnas=%4 hscroll max=%5").arg(tw->viewport()->width()).arg(tw->viewport()->height()).arg(tw->header()->count()).arg(tot).arg(tw->horizontalScrollBar()->maximum()));
                }
        });        // prueba de tooltips: dispara un tooltip REAL de Qt dentro de PT (PTSTYLE_TIPTEST=1) para comprobar el reemplazo sin cursor físico
        if (qEnvironmentVariableIntValue("PTSTYLE_TIPTEST") == 1) {
            auto *tt = new QTimer(this); tt->setInterval(10000);
            connect(tt, &QTimer::timeout, this, [tt]() {
                static int veces = 0; if (++veces > 6) { tt->stop(); return; }
                for (QWidget *w : QApplication::topLevelWidgets()) {
                    if (!w->isVisible() || w->width() < 800) continue;
                    QToolTip::hideText();
                    QToolTip::showText(w->mapToGlobal(QPoint(w->width() - 520, 150)), QStringLiteral("Zoom In  (prueba de tooltip)"), w, QRect(), 8000);
                    logLine(QString("tooltip de prueba %1 mostrado sobre %2").arg(veces).arg(QString::fromLatin1(w->metaObject()->className())));
                    break;
                }
            });
            QTimer::singleShot(9000, this, [tt]() { tt->start(); });
        }        // volcado de las clases de widgets de la paleta inferior (para animarlos)
        if (qEnvironmentVariableIntValue("PTSTYLE_DUMP") == 1) QTimer::singleShot(4000, this, [this]() {
            QHash<QString, int> n; QHash<QString, QString> ej;
            for (QWidget *w : QApplication::allWidgets()) {
                bool in = false; for (QObject *p = w; p; p = p->parent()) if (p->inherits("CNetworkComponentBox")) { in = true; break; }
                if (!in) continue;
                const QString c = QString::fromLatin1(w->metaObject()->className());
                n[c]++; if (!ej.contains(c)) ej[c] = QString("%1x%2 visible=%3 hijoDe=%4").arg(w->width()).arg(w->height()).arg(w->isVisible()).arg(w->parent() ? w->parent()->metaObject()->className() : "-");
            }
            for (auto it = n.begin(); it != n.end(); ++it) logLine(QString("paleta: %1 x%2  ej: %3").arg(it.key()).arg(it.value()).arg(ej[it.key()]));
            int k = 0;
            for (QWidget *w : QApplication::allWidgets()) {
                if (!w->inherits("CDeviceButton") || !w->isVisible()) continue;
                QString s = QString("CDeviceButton %1x%2 dpr=%3 | QAbstractButton=%4 QPushButton=%5 QToolButton=%6 QLabel=%7")
                    .arg(w->width()).arg(w->height()).arg(w->devicePixelRatioF()).arg(w->inherits("QAbstractButton")).arg(w->inherits("QPushButton")).arg(w->inherits("QToolButton")).arg(w->inherits("QLabel"));
                if (auto *b = qobject_cast<QAbstractButton *>(w)) {
                    QString tam; for (const QSize &z : b->icon().availableSizes()) tam += QString("%1x%2 ").arg(z.width()).arg(z.height());
                    s += QString(" | icono nulo=%1 iconSize=%2x%3 tamanos=%4 checkable=%5").arg(b->icon().isNull()).arg(b->iconSize().width()).arg(b->iconSize().height()).arg(tam).arg(b->isCheckable());
                }
                s += QString(" | objectName=%1 accName=%2 toolTip=%3 statusTip=%4 text=%5").arg(w->objectName(), w->accessibleName(), w->toolTip(), w->statusTip(), qobject_cast<QAbstractButton *>(w) ? qobject_cast<QAbstractButton *>(w)->text() : QString());
                QString props; for (const QByteArray &pn : w->dynamicPropertyNames()) props += QString::fromLatin1(pn) + "=" + w->property(pn.constData()).toString() + ";";
                logLine(s + " | props: " + props); if (++k >= 6) break;
            }
        });
    }

private:
    void loadCss()
    {
        QFile f(qssPath());
        if (f.open(QIODevice::ReadOnly | QIODevice::Text)) css = QString::fromUtf8(f.readAll());
        else logLine("no se pudo leer " + qssPath());
    }
    void maybeStyle(QWidget *w)
    {
        if (!(w->inherits("QTreeView") || w->inherits("QTableView"))) return;
        if (w->property("ptstyled").toBool()) return;
        w->setProperty("ptstyled", true);
        w->setStyleSheet(css);
        styled.append(QPointer<QWidget>(w));
        logLine(QString("estilizado: %1 (%2)").arg(w->metaObject()->className(), w->accessibleName()));
    }
    QFileSystemWatcher *watcher = nullptr;
    bool inWheel = false;
    bool zoomEnabled = qEnvironmentVariableIntValue("PTSTYLE_NOZOOM") == 0;
    double zoomMs = 150.0;
    bool sharpEnabled = qEnvironmentVariableIntValue("PTSTYLE_NOSHARP") == 0;
    bool hoverEnabled = qEnvironmentVariableIntValue("PTSTYLE_NOHOVER") == 0;
    bool scrollEnabled = qEnvironmentVariableIntValue("PTSTYLE_NOSCROLL") == 0;
    double scrollTauMs = 55.0;
    QTimer *scrollTimer = nullptr;
    QElapsedTimer scrollClock;
    QHash<QAbstractScrollArea *, AreaState> scrolls;
    QTimer *zoomTimer = nullptr;
    QElapsedTimer zoomClock;
    QPointer<QGraphicsView> zoomView;
    ViewState zoomFrom, zoomTo;
    QString css;
    QList<QPointer<QWidget>> styled;
};

class PtStylePlugin : public QGenericPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QGenericPluginFactoryInterface_iid FILE "ptstyle.json")
public:
    PtStylePlugin(QObject *parent = nullptr) : QGenericPlugin(parent) { }
    QObject *create(const QString &name, const QString &spec) override
    {
        Q_UNUSED(spec);
        if (name.compare(QLatin1String("ptstyle"), Qt::CaseInsensitive) != 0) return nullptr;
        HMODULE hm = nullptr;
        GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
                           reinterpret_cast<LPCWSTR>(&logLine), &hm);
        wchar_t buf[MAX_PATH] = {};
        GetModuleFileNameW(hm, buf, MAX_PATH);
        g_dir = QFileInfo(QString::fromWCharArray(buf)).absolutePath();
        const QString envDir = qEnvironmentVariable("PTSTYLE_DIR");
        if (!envDir.isEmpty() && QDir(envDir).exists()) g_dir = QDir(envDir).absolutePath();
        logLine("plugin cargado desde " + g_dir);
        auto *s = new Styler;
        QMetaObject::invokeMethod(s, "start", Qt::QueuedConnection);
        return s;
    }
};

#include "ptstyle.moc"
