:- encoding(utf8).
:- use_module(library(http/json)).
:- ensure_loaded('vencimientos.pl').

% Puente JSON: los datos recibidos nunca se consultan como codigo Prolog.
:- initialization(api_main, main).
api_main :-
    catch((json_read_dict(current_input, Peticion), cargar_inventario,
           ejecutar_api(Peticion, Respuesta), json_write_dict(current_output, Respuesta, [width(0)]), nl),
          Error, (print_message(error, Error), halt(1))).

ejecutar_api(_{action:"inventory"}, Respuesta) :- !, inventario_json(Respuesta).
ejecutar_api(_{action:"demo"}, Respuesta) :- !,
    cargar_ejemplos(Agregados, Existentes), inventario_json(Inventario),
    put_dict(_{demo_added:Agregados, demo_existing:Existentes}, Inventario, Respuesta).
ejecutar_api(P, Respuesta) :- P.action == "add", !,
    parsear_fecha(P.expiry, Fecha), siguiente_id(Id),
    assertz(producto(Id, P.name, P.category, P.quantity, Fecha)), guardar_inventario,
    inventario_json(Respuesta).
ejecutar_api(P, Respuesta) :- P.action == "exit", !,
    ( producto(P.id,N,C,Q,F) ->
        ( P.quantity =< Q ->
            retract(producto(P.id,N,C,Q,F)), Restantes is Q - P.quantity,
            (Restantes > 0 -> assertz(producto(P.id,N,C,Restantes,F)); true),
            guardar_inventario, inventario_json(Respuesta)
        ; Respuesta = _{error:"La salida supera la cantidad disponible.", code:400} )
    ; Respuesta = _{error:"No se encontró el lote.", code:404} ).
ejecutar_api(P, Respuesta) :- P.action == "delete", !,
    ( retract(producto(P.id,_,_,_,_)) -> guardar_inventario, inventario_json(Respuesta)
    ; Respuesta = _{error:"No se encontró el lote.", code:404} ).

to_json(producto(Id,N,C,Q,F), _{id:Id,name:N,category:C,quantity:Q,expiry:FT,days:D,status:E,recommendation:Consejo}) :-
    dias_restantes(F,D), estado(D,E), fecha_texto(F,FT), consejo(D,Q,Consejo).
es_urgente(producto(_,_,_,_,F)) :- dias_restantes(F,D), umbral_urgente(U), D >= 0, D =< U.
inventario_json(_{today:HoyTexto, products:Productos, summary:Resumen}) :-
    hoy(Hoy), fecha_texto(Hoy,HoyTexto), lotes_ordenados(Lotes),
    maplist(to_json,Lotes,Productos), length(Lotes,Total), sumar_unidades(Lotes,Unidades),
    include(es_vencido,Lotes,Vencidos), sumar_unidades(Vencidos,UV),
    include(es_por_vencer,Lotes,Proximos), sumar_unidades(Proximos,UP),
    include(es_urgente,Lotes,Urgentes), length(Urgentes,NU),
    Resumen = _{total_lots:Total,total_units:Unidades,expired_units:UV,expiring_units:UP,urgent_lots:NU}.
