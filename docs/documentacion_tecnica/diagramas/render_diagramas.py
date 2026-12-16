"""Renderiza las láminas de diagramas de Mordisko con Matplotlib/Pillow locales.

Las fuentes Mermaid editables están en esta misma carpeta. Matplotlib se usa
solo para exportar PNG; no se agrega como dependencia funcional del producto.
"""
from pathlib import Path
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch, FancyArrowPatch, Rectangle

OUT = Path(__file__).parent / "imagenes"
OUT.mkdir(parents=True, exist_ok=True)
NAVY = "#24364B"
INK = "#263238"
MUTED = "#52606D"
BLUE = "#E8F1FA"
TEAL = "#E4F2EF"
GOLD = "#FBF1D8"
LILAC = "#EFEAF7"
GRAY = "#F0F2F4"
WHITE = "#FFFFFF"
EDGE = "#5B6875"

def canvas(title, subtitle, size=(13, 7)):
    fig, ax = plt.subplots(figsize=size, dpi=240)
    fig.patch.set_facecolor(WHITE)
    ax.set_facecolor(WHITE)
    ax.set_xlim(0, 12)
    ax.set_ylim(0, 8)
    ax.axis("off")
    ax.text(6, 7.62, title, ha="center", va="center", fontsize=21,
            fontweight="bold", color=NAVY)
    ax.text(6, 7.22, subtitle, ha="center", va="center", fontsize=10.5,
            color=MUTED)
    return fig, ax

def box(ax, x, y, w, h, label, fill=BLUE, fontsize=11, edge=NAVY,
        weight="normal", radius=0.12):
    patch = FancyBboxPatch((x-w/2, y-h/2), w, h,
                           boxstyle=f"round,pad=0.04,rounding_size={radius}",
                           linewidth=1.45, edgecolor=edge, facecolor=fill, zorder=3)
    ax.add_patch(patch)
    ax.text(x, y, label, ha="center", va="center", fontsize=fontsize,
            color=INK, fontweight=weight, linespacing=1.25, zorder=4)

def arrow(ax, a, b, label=None, rad=0.0, color=EDGE, style="-|>", lw=1.35,
          label_offset=(0, 0.16), fontsize=8.5, dashed=False):
    patch = FancyArrowPatch(a, b, arrowstyle=style, mutation_scale=13,
                            linewidth=lw, color=color,
                            connectionstyle=f"arc3,rad={rad}",
                            linestyle="--" if dashed else "-", zorder=2)
    ax.add_patch(patch)
    if label:
        mx, my = (a[0]+b[0])/2 + label_offset[0], (a[1]+b[1])/2 + label_offset[1]
        ax.text(mx, my, label, ha="center", va="center", fontsize=fontsize,
                color=INK, bbox=dict(facecolor=WHITE, edgecolor="none", alpha=.94, pad=1.8),
                zorder=5)

def save(fig, name):
    fig.savefig(OUT / name, dpi=240, bbox_inches="tight", pad_inches=.22,
                facecolor=WHITE, metadata={"Software": "Matplotlib"})
    plt.close(fig)

def architecture():
    fig, ax = canvas("Arquitectura general de Mordisko",
                     "Entorno de desarrollo: navegador/Vite separado de Laravel y servicios Docker Compose", (14, 8))
    box(ax, 1.2, 5.45, 1.8, .9, "Usuario\n(roles del sistema)", GRAY)
    box(ax, 3.5, 5.45, 2.15, 1.05, "Navegador\nVue 3 + TypeScript", BLUE)
    box(ax, 6.25, 5.45, 2.1, 1.05, "Servicios HTTP\nfetch · JSON · Bearer", TEAL)
    box(ax, 9.15, 5.45, 2.25, 1.05, "Laravel API\nRutas y middleware", GOLD)
    arrow(ax, (2.1,5.45),(2.4,5.45))
    arrow(ax, (4.6,5.45),(5.2,5.45))
    arrow(ax, (7.3,5.45),(8.0,5.45),"HTTP /api",label_offset=(0,.2))
    box(ax, 8.1, 3.5, 2.0, .95, "Controladores\nValidación y flujo", GOLD)
    box(ax, 5.2, 3.5, 2.05, .95, "Modelos Eloquent\ny consultas DB", LILAC)
    box(ax, 10.6, 3.5, 2.05, .95, "Servicios de\naplicación existentes", TEAL)
    arrow(ax,(9.15,4.9),(8.45,4.0))
    arrow(ax,(8.9,3.5),(6.25,3.5))
    arrow(ax,(9.0,3.95),(10.0,3.95))
    box(ax, 7.9, 1.65, 2.45, 1.15, "PostgreSQL 17\nTablas · funciones · procedimientos\n· vistas · triggers", BLUE, fontsize=9)
    arrow(ax,(5.2,3.0),(7.25,2.1),"SQL",label_offset=(0,.16))
    arrow(ax,(10.6,3.0),(8.8,2.1))
    # Boundaries clarify deployment without suggesting the frontend is containerized.
    ax.add_patch(FancyBboxPatch((.25,4.75),7.35,1.55,boxstyle="round,pad=.06,rounding_size=.12",
                                fill=False,linestyle="--",linewidth=1.2,edgecolor="#97A3AF",zorder=1))
    ax.text(.45,6.48,"Equipo de desarrollo: navegador y Vite",fontsize=9,color=MUTED)
    ax.add_patch(FancyBboxPatch((7.75,.85),4.0,5.55,boxstyle="round,pad=.06,rounding_size=.12",
                                fill=False,linestyle="--",linewidth=1.2,edgecolor="#97A3AF",zorder=1))
    ax.text(7.95,6.48,"Docker Compose: backend y base de datos",fontsize=9,color=MUTED)
    box(ax, 10.35, 1.25, 1.55, .62, "pgAdmin\n(opcional)", GRAY, fontsize=8.5)
    arrow(ax,(9.2,1.65),(9.55,1.4),"admin",fontsize=7.5,label_offset=(.05,.12))
    save(fig,"arquitectura_general.png")

def components():
    fig, ax = canvas("Estructura de componentes y capas",
                     "Organización reconocible en el código; no todas las operaciones usan una capa uniforme", (13, 7.2))
    cols=[(1.35,"Frontend",BLUE),(4.0,"Entrada API",GOLD),(6.6,"Aplicación Laravel",TEAL),(10.15,"Persistencia",LILAC)]
    for x,label,_ in cols:
        ax.text(x,6.65,label,ha="center",fontsize=13,fontweight="bold",color=NAVY)
    box(ax,1.35,5.4,2.15,.85,"Views / componentes\nVue",BLUE,fontsize=9.5)
    box(ax,1.35,3.8,2.15,.85,"Servicios HTTP\nfrontend/src/services",TEAL,fontsize=9.5)
    arrow(ax,(1.35,4.95),(1.35,4.25),"invoca")
    box(ax,4.0,5.4,2.2,.85,"routes/api.php",GOLD)
    box(ax,4.0,3.8,2.2,.85,"Middleware\nauth:sanctum / rol",GOLD,fontsize=9.5)
    arrow(ax,(4.0,4.95),(4.0,4.25))
    box(ax,6.6,5.4,2.25,.85,"Controladores\napp/Http/Controllers",TEAL,fontsize=9.5)
    box(ax,6.6,3.8,2.25,.85,"Servicios\napp/Services (cuando aplica)",TEAL,fontsize=9)
    box(ax,6.6,2.2,2.25,.85,"Modelos Eloquent\napp/Models",LILAC,fontsize=9.5)
    arrow(ax,(6.6,4.95),(6.6,4.25))
    arrow(ax,(6.6,3.35),(6.6,2.65))
    box(ax,10.15,4.4,2.4,.85,"PostgreSQL\nTablas y restricciones",BLUE,fontsize=9.5)
    box(ax,10.15,2.6,2.4,.95,"Funciones, procedimientos,\nvistas y triggers",LILAC,fontsize=9)
    arrow(ax,(2.45,3.8),(2.9,5.4),"HTTP JSON",rad=-.12,label_offset=(0,.15))
    arrow(ax,(5.1,5.4),(5.5,5.4))
    arrow(ax,(7.72,2.2),(8.95,4.4),"ORM / SQL",rad=.1,label_offset=(.15,0))
    arrow(ax,(8.85,5.4),(9.0,4.4),"consultas / CALL",label_offset=(.45,0),fontsize=7.5)
    arrow(ax,(10.15,3.95),(10.15,3.1))
    ax.text(6, .8,"HTTP une frontend y backend; la autorización efectiva corresponde al servidor.",
            ha="center",fontsize=10,color=MUTED)
    save(fig,"estructura_componentes.png")

def patterns():
    fig, ax = canvas("Patrones y estilos arquitectónicos comprobados",
                     "Solo se representan cliente-servidor y organización MVC reconocible en el repositorio", (13, 6.7))
    # Two explicit areas, avoid implying Service Layer as a confirmed formal pattern.
    ax.add_patch(FancyBboxPatch((.55,1.4),5.15,4.95,boxstyle="round,pad=.08,rounding_size=.15",
                                facecolor="#F8FBFE",edgecolor="#8AA6C1",linewidth=1.5))
    ax.add_patch(FancyBboxPatch((6.25,1.4),5.15,4.95,boxstyle="round,pad=.08,rounding_size=.15",
                                facecolor="#FCFAF6",edgecolor="#B9A36B",linewidth=1.5))
    ax.text(3.12,5.92,"Estilo cliente-servidor · VERIFICADO",ha="center",fontsize=12,fontweight="bold",color=NAVY)
    box(ax,1.9,4.45,1.8,1.0,"Cliente\nVue + fetch",BLUE)
    box(ax,4.35,4.45,1.8,1.0,"Servidor\nLaravel API",GOLD)
    box(ax,4.35,2.55,1.8,1.0,"Persistencia\nPostgreSQL",LILAC)
    arrow(ax,(2.8,4.45),(3.45,4.45),"HTTP / JSON",label_offset=(0,.22))
    arrow(ax,(4.35,3.95),(4.35,3.05),"SQL",label_offset=(.4,0))
    ax.text(8.82,5.92,"Organización MVC · VERIFICADO",ha="center",fontsize=12,fontweight="bold",color=NAVY)
    box(ax,7.3,4.55,1.45,.85,"Rutas API\nentrada",GOLD,fontsize=9)
    box(ax,9.15,4.55,1.45,.85,"Controladores\ncoordinación",TEAL,fontsize=9)
    box(ax,10.95,4.55,1.45,.85,"Modelos\npersistencia",LILAC,fontsize=9)
    arrow(ax,(8.03,4.55),(8.42,4.55),"despacha",label_offset=(0,.25),fontsize=7.5)
    arrow(ax,(9.88,4.55),(10.22,4.55),"consulta",label_offset=(0,.25),fontsize=7.5)
    ax.text(9.15,3.2,"Evidencia: backend/routes/api.php,\napp/Http/Controllers y app/Models",
            ha="center",fontsize=9,color=MUTED)
    ax.text(6,.75,"No se atribuyen patrones GoF ni una Service Layer uniforme sin evidencia suficiente.",
            ha="center",fontsize=9,color=MUTED)
    save(fig,"patrones_implementacion.png")

def deployment():
    fig, ax = canvas("Diagrama de despliegue de Mordisko",
                     "Configuración declarada en compose.yaml; frontend Vite se ejecuta en el host", (14, 7.5))
    # host boundary
    ax.add_patch(FancyBboxPatch((.35,1.0),3.25,5.85,boxstyle="round,pad=.08,rounding_size=.15",
                                fill=False,linestyle="--",linewidth=1.4,edgecolor="#8AA6C1"))
    ax.text(1.98,6.55,"Equipo Windows de desarrollo",ha="center",fontsize=11,fontweight="bold",color=NAVY)
    box(ax,1.95,5.25,2.25,.9,"Navegador",GRAY)
    box(ax,1.95,3.75,2.25,1.0,"Node.js + Vite\nfrontend (fuera de Compose)",BLUE,fontsize=9)
    arrow(ax,(1.95,4.7),(1.95,5.25),"sirve UI",label_offset=(.45,0))
    ax.add_patch(FancyBboxPatch((4.0,.75),7.55,6.1,boxstyle="round,pad=.08,rounding_size=.15",
                                fill=False,linestyle="--",linewidth=1.4,edgecolor="#B9A36B"))
    ax.text(7.77,6.55,"Docker Compose",ha="center",fontsize=12,fontweight="bold",color=NAVY)
    box(ax,6.0,4.65,2.5,1.25,"backend\nPHP 8.3 CLI + Laravel\n./backend → /var/www/html\nhost :8000",GOLD,fontsize=8.8)
    box(ax,9.55,4.65,2.55,1.25,"db\nPostgreSQL 17\nhost :5432",BLUE,fontsize=9.5)
    box(ax,9.55,2.55,2.55,1.0,"pgAdmin (opcional)\nhost :5050",GRAY,fontsize=9)
    arrow(ax,(7.25,4.65),(8.27,4.65),"red interna: db:5432",label_offset=(0,.3),fontsize=8)
    arrow(ax,(9.55,3.05),(9.55,4.02),"admin",label_offset=(.4,0))
    arrow(ax,(3.05,3.75),(4.75,4.65),"proxy /api → localhost:8000",rad=-.12,label_offset=(0,.25),fontsize=8)
    box(ax,6.05,1.6,2.25,.72,"Volumen postgres_data",TEAL,fontsize=8.5)
    arrow(ax,(7.15,1.96),(9.0,4.0),"persistencia",rad=-.12,label_offset=(.05,.08),fontsize=7.5)
    box(ax,9.55,1.25,2.3,.58,"Volumen pgadmin_data",TEAL,fontsize=8)
    arrow(ax,(9.55,1.54),(9.55,2.04))
    save(fig,"despliegue_mordisko.png")

def packaging():
    fig, ax = plt.subplots(figsize=(16,9),dpi=240)
    fig.patch.set_facecolor(WHITE); ax.set_facecolor(WHITE)
    ax.set_xlim(0,16); ax.set_ylim(0,9); ax.axis("off")
    ax.text(8,8.62,"Estructura de empaquetamiento de Mordisko",ha="center",va="center",
            fontsize=21,fontweight="bold",color=NAVY)
    ax.text(8,8.2,"Paquetes y carpetas del repositorio, con dependencias principales entre frontend, API y SQL",
            ha="center",va="center",fontsize=10.5,color=MUTED)
    panels=[(2.55,"Frontend · Vue/TypeScript",BLUE),(7.95,"Backend · Laravel/PHP",GOLD),(13.35,"Base de datos · PostgreSQL",LILAC)]
    for x,title,fill in panels:
        ax.add_patch(FancyBboxPatch((x-2.45,1.42),4.9,6.15,
            boxstyle="round,pad=.06,rounding_size=.14",facecolor="#FBFCFD",
            edgecolor="#A8B3BE",linewidth=1.25,zorder=0))
        ax.text(x,7.25,title,ha="center",va="center",fontsize=11.3,fontweight="bold",color=NAVY)

    # Frontend package contents
    fe=[("frontend/",6.35),("src/App.vue · main.ts · style.css",5.45),
        ("src/views/ · pantallas",4.55),("src/components/ · UI reutilizable",3.65),
        ("src/services/ · API y estado",2.75),("src/assets/",1.85)]
    for label,y in fe: box(ax,2.55,y,4.1,.62,label,BLUE,fontsize=8.5)

    # Laravel packages
    be=[("backend/",6.35),("routes/api.php",5.45),
        ("app/Http/Middleware/",4.55),("app/Http/Controllers/Api/",3.65),
        ("app/Models/",2.75),("app/Services/ · backend/tests/",1.85)]
    for label,y in be: box(ax,7.95,y,4.1,.62,label,GOLD,fontsize=8.5)

    # Database scripts
    db=[("database/scripts/",6.35),("Tables/ · Views/",5.45),
        ("Functions/",4.55),("Procedure/",3.65),
        ("Triggers/",2.75),("Queries/",1.85)]
    for label,y in db: box(ax,13.35,y,4.1,.62,label,LILAC,fontsize=8.5)

    # Cross-package dependencies, routed through the whitespace between groups.
    arrow(ax,(4.62,2.75),(5.88,5.45),"HTTP / JSON",label_offset=(.08,.02),fontsize=7.8)
    arrow(ax,(10.02,3.65),(11.28,3.65),"SQL / CALL",label_offset=(0,.23),fontsize=7.8)
    ax.text(8,.86,"Infraestructura/documentación: compose.yaml · docker/php/Dockerfile · docs/",
            ha="center",va="center",fontsize=9,color=MUTED,
            bbox=dict(boxstyle="round,pad=.45",facecolor=GRAY,edgecolor="#B8C1CA"))
    save(fig,"estructura_empaquetamiento.png")

def sequence(name, title, participants, messages, size=(14,10)):
    total=max(8.5, len(messages)*.62+1.9)
    fig, ax = plt.subplots(figsize=(14,max(9,total*1.15)),dpi=240)
    fig.patch.set_facecolor(WHITE)
    ax.set_facecolor(WHITE)
    ax.set_xlim(0,12)
    ax.set_ylim(0,total)
    ax.axis("off")
    ax.text(6,total-.32,title,ha="center",va="center",fontsize=20,fontweight="bold",color=NAVY)
    ax.text(6,total-.76,"Secuencia conceptual basada en rutas y código; las llamadas de retorno muestran respuesta",
            ha="center",va="center",fontsize=9.5,color=MUTED)
    n=len(participants)
    xs=[1.0+i*(10.0/max(n-1,1)) for i in range(n)]
    top=total-1.45
    bottom=.6
    for x,label in zip(xs,participants):
        box(ax,x,top,1.65,.72,label,BLUE,fontsize=8.5)
        ax.plot([x,x],[top-.38,bottom],color="#9AA5B1",linewidth=.9,linestyle=(0,(3,3)),zorder=1)
    usable=top-.92-bottom
    step=usable/max(len(messages),1)
    for i,(src,dst,text,kind) in enumerate(messages):
        y=top-1.0-i*step
        if kind=="return":
            arrow(ax,(xs[src],y),(xs[dst],y),text,color="#657786",style="-|>",lw=1.05,
                  label_offset=(0,.13),fontsize=7.6,dashed=True)
        elif kind=="self":
            ax.annotate("",xy=(xs[src]+.34,y-.12),xytext=(xs[src],y-.12),
                        arrowprops=dict(arrowstyle="-|>",color=EDGE,lw=1.1,
                                        connectionstyle="angle,angleA=0,angleB=90,rad=0"))
            ax.text(xs[src]+.55,y-.14,text,ha="left",va="center",fontsize=7.6,color=INK,
                    bbox=dict(facecolor=WHITE,edgecolor="none",alpha=.94,pad=1.5))
        else:
            arrow(ax,(xs[src],y),(xs[dst],y),text,label_offset=(0,.14),fontsize=7.5)
    save(fig,name)

def sequences():
    sequence("secuencia_registro_pedido.png","Secuencia: registro de pedido web",
      ["Cliente","ConfirmOrder\nView","orders.ts","PedidoController\n.store","Validator","PostgreSQL"],[
       (0,1,"Confirma carrito", "call"),(1,2,"Líneas y personalización","call"),(2,3,"POST /api/pedidos · Bearer","call"),
       (3,3,"Autoriza cliente y valida caja","self"),(3,5,"Lee receta/opciones","call"),(3,4,"Valida personalización","call"),
       (4,3,"Resultado validación","return"),(3,5,"fn_generar_numero_pedido + CALL sp_registrar_pedido","call"),
       (5,3,"Resultado / excepción SQL","return"),(3,2,"JSON éxito o error","return"),(2,1,"Presenta resultado","return")],(14,10))
    sequence("secuencia_gestion_pedido.png","Secuencia: gestión de pedidos",
      ["Personal","StaffOrders\nView","staff-orders.ts","API Laravel","auth / rol","PostgreSQL"],[
       (0,1,"Abre gestión y filtra","call"),(1,2,"Solicita página/estado","call"),(2,3,"GET /api/pedidos/gestion","call"),
       (3,4,"Verifica identidad y rol","call"),(4,3,"Autorizado","return"),(3,5,"Consulta pedidos/detalles","call"),
       (5,3,"Filas y estados","return"),(3,1,"JSON paginado","return"),(0,1,"Selecciona acción del pedido","call"),
       (1,3,"POST/PUT de acción","call"),(3,4,"Verifica rol","call"),(3,5,"Ejecuta transición SQL permitida","call"),
       (5,3,"Resultado/error de regla","return"),(3,1,"Respuesta y actualización","return")],(14,11))
    sequence("secuencia_pago.png","Secuencia: confirmación de pago de plataforma",
      ["Personal","Gestión de\npedidos","PagoController","auth / rol","sp_confirmar_pago","PostgreSQL"],[
       (0,1,"Confirma pago elegible","call"),(1,2,"POST /api/pagos/{id}/confirmar","call"),(2,3,"Comprueba rol","call"),
       (3,2,"Autorizado","return"),(2,4,"Invoca procedimiento","call"),(4,5,"Valida pedido listo, pago pendiente y caja","call"),
       (5,4,"Actualiza pago/venta una vez","return"),(4,2,"Resultado o error","return"),(2,1,"JSON","return"),(1,1,"Actualiza pedido en pantalla","self")],(14,10))
    sequence("secuencia_venta_presencial.png","Secuencia: venta y entrega presencial",
      ["Personal","Presential\nOrderView","presential-\norders.ts","PedidoController","Procedimientos SQL","PostgreSQL"],[
       (0,1,"Registra artículos","call"),(1,2,"Envía pedido/método","call"),(2,3,"POST /api/pedidos/presenciales + Idempotency-Key","call"),
       (3,3,"Comprueba rol, clave y menú","self"),(3,4,"CALL sp_registrar_venta_presencial","call"),
       (4,5,"Pedido + pago confirmado + venta","call"),(5,3,"Resultado","return"),(3,1,"Pedido registrado","return"),
       (0,1,"Marca entrega","call"),(1,3,"POST .../entregar-presencial","call"),(3,4,"CALL sp_entregar_pedido_presencial","call"),
       (4,5,"Valida tipo/estado; entrega sin cobrar","call"),(5,3,"Resultado/error","return"),(3,1,"Respuesta","return")],(14,11))
    sequence("secuencia_apertura_cierre_caja.png","Secuencia: apertura y cierre de caja",
      ["Personal","CashManagement\nView","Servicio HTTP\nde caja","CajaController","Procedimiento SQL","PostgreSQL"],[
       (0,1,"Consulta caja o solicita apertura/cierre","call"),(1,2,"Ejecuta acción","call"),(2,3,"Solicitud autenticada","call"),
       (3,5,"Consulta estado/resumen","call"),(5,3,"Estado/totales","return"),(3,4,"CALL sp_abrir_caja o sp_cerrar_caja","call"),
       (4,5,"Valida actor/estado y opera","call"),(5,4,"Resultado","return"),(4,3,"Resultado o error","return"),
       (3,1,"JSON y actualización de vista","return")],(14,9.5))

if __name__ == "__main__":
    architecture()
    components()
    patterns()
    packaging()
    deployment()
    sequences()
    print("PNG generados:")
    for p in sorted(OUT.glob("*.png")):
        print(f"{p.name}: {p.stat().st_size} bytes")
