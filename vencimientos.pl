:- encoding(utf8).
:- use_module(library(readutil)).
:- use_module(library(lists)).
:- use_module(library(pairs)).
:- dynamic producto/5.
:- dynamic archivo_datos/1.

% producto(Id, Nombre, Categoria, Cantidad, fecha(Año, Mes, Dia)).
:- prolog_load_context(directory, Directorio),
   directory_file_path(Directorio, 'inventario.pldata', Archivo),
   asserta(archivo_datos(Archivo)).

% Cambia estos valores para ajustar los plazos de alerta.
umbral_urgente(3).
umbral_proximo(7).

iniciar :- cargar_inventario, nl,
    writeln('============================================'),
    writeln('  ALERTA FRESCA | Control de vencimientos'),
    writeln('============================================'), menu.
menu :- nl,
    writeln('1. Ver inventario ordenado por vencimiento'),
    writeln('2. Registrar un lote'),
    writeln('3. Ver alertas'),
    writeln('4. Ver recomendaciones y resumen'),
    writeln('5. Registrar salida de unidades'),
    writeln('6. Cargar datos de ejemplo'),
    writeln('0. Salir'),
    leer_linea('Elige una opcion: ', Opcion),
    ( Opcion == "0" -> writeln('Hasta pronto.')
    ; ejecutar_opcion(Opcion), menu ).
ejecutar_opcion("1") :- !, mostrar_inventario.
ejecutar_opcion("2") :- !, registrar_lote.
ejecutar_opcion("3") :- !, mostrar_alertas.
ejecutar_opcion("4") :- !, mostrar_resumen.
ejecutar_opcion("5") :- !, registrar_salida.
ejecutar_opcion("6") :- !, cargar_ejemplo.
ejecutar_opcion(_) :- writeln('Opcion no valida. Intenta nuevamente.').
leer_linea(Mensaje, Texto) :- write(Mensaje), flush_output,
    read_line_to_string(user_input, Entrada),
    ( Entrada == end_of_file -> nl, writeln('Hasta pronto.'), halt
    ; normalize_space(string(Texto), Entrada) ).
pedir_texto(Mensaje, Texto) :- leer_linea(Mensaje, T),
    ( T \= "" -> Texto = T
    ; writeln('El texto no puede estar vacio.'), pedir_texto(Mensaje, Texto) ).
pedir_entero(Mensaje, Minimo, N) :- leer_linea(Mensaje, T),
    ( catch(number_string(Numero, T), _, fail), integer(Numero), Numero >= Minimo -> N = Numero
    ; format('Escribe un entero mayor o igual a ~d.~n', [Minimo]), pedir_entero(Mensaje, Minimo, N) ).
pedir_fecha(Fecha) :- leer_linea('Fecha de vencimiento (AAAA-MM-DD): ', T),
    ( parsear_fecha(T, Fecha) -> true
    ; writeln('Fecha invalida. Ejemplo: 2027-05-09.'), pedir_fecha(Fecha) ).
parsear_fecha(Texto, fecha(A, M, D)) :-
    split_string(Texto, "-", "", [AS, MS, DS]),
    string_length(AS, 4), string_length(MS, 2), string_length(DS, 2),
    maplist(solo_digitos, [AS, MS, DS]),
    number_string(A, AS), number_string(M, MS), number_string(D, DS),
    A >= 1900, A =< 9999, between(1, 12, M),
    dias_del_mes(A, M, Max), between(1, Max, D).
solo_digitos(S) :- string_codes(S, Cs), Cs \= [], maplist(digito, Cs).
digito(C) :- code_type(C, digit).
dias_del_mes(A, 2, 29) :- (0 is A mod 400 ; 0 is A mod 4, A mod 100 =\= 0), !.
dias_del_mes(_, 2, 28) :- !.
dias_del_mes(_, M, 30) :- memberchk(M, [4,6,9,11]), !.
dias_del_mes(_, _, 31).
hoy(fecha(A, M, D)) :- get_time(T), stamp_date_time(T, date(A,M,D,_,_,_,_,_,_), local).
% Mediodia UTC evita errores por cambios de horario de verano.
numero_dia(fecha(A,M,D), N) :-
    date_time_stamp(date(A,M,D,12,0,0,0,-,-), Marca), N is floor(Marca / 86400).
dias_restantes(Fecha, Dias) :- hoy(Hoy), numero_dia(Hoy, N1), numero_dia(Fecha, N2), Dias is N2 - N1.
estado(D, 'VENCIDO') :- D < 0, !.
estado(0, 'VENCE HOY') :- !.
estado(D, 'URGENTE') :- umbral_urgente(U), D =< U, !.
estado(D, 'PROXIMO') :- umbral_proximo(P), D =< P, !.
estado(_, 'VIGENTE').
fecha_texto(fecha(A,M,D), Texto) :-
    format(string(Texto), '~|~`0t~d~4+-~|~`0t~d~2+-~|~`0t~d~2+', [A,M,D]).
siguiente_id(Id) :- findall(I, producto(I,_,_,_,_), Ids),
    ( Ids = [] -> Id = 1 ; max_list(Ids, Max), Id is Max + 1 ).
registrar_lote :- pedir_texto('Nombre del producto: ', Nombre),
    pedir_texto('Categoria: ', Categoria),
    pedir_entero('Cantidad de unidades: ', 1, Cantidad), pedir_fecha(Fecha), siguiente_id(Id),
    assertz(producto(Id, Nombre, Categoria, Cantidad, Fecha)), guardar_inventario,
    format('Lote ~d registrado correctamente.~n', [Id]).
lotes_ordenados(Lotes) :-
    findall(Clave-producto(Id,N,C,Q,F),
      (producto(Id,N,C,Q,F), numero_dia(F, Dia), Clave = Dia-Id), Pares),
    keysort(Pares, Ordenados), pairs_values(Ordenados, Lotes).
mostrar_inventario :- lotes_ordenados(Lotes), nl,
    ( Lotes = [] -> writeln('El inventario esta vacio. Usa la opcion 2 o 6.')
    ; writeln('Inventario: primero los lotes con fecha mas cercana (FEFO).'), maplist(mostrar_lote, Lotes) ).
mostrar_lote(producto(Id, Nombre, Categoria, Cantidad, Fecha)) :-
    dias_restantes(Fecha, Dias), estado(Dias, Estado), fecha_texto(Fecha, FT),
    format('#~d | ~s | ~s | ~d unidades | ~s | ~w | dias: ~d~n',
           [Id, Nombre, Categoria, Cantidad, FT, Estado, Dias]).
mostrar_alertas :- lotes_ordenados(Lotes), include(es_alerta, Lotes, Alertas), nl,
    ( Alertas = [] -> writeln('No hay lotes en estado de alerta.')
    ; writeln('Alertas: lotes vencidos o proximos a vencer.'), maplist(mostrar_lote, Alertas) ).
es_alerta(producto(_,_,_,_,F)) :- dias_restantes(F, D), umbral_proximo(P), D =< P.
mostrar_resumen :- lotes_ordenados(Lotes), length(Lotes, Total),
    include(es_vencido, Lotes, Vencidos), include(es_por_vencer, Lotes, Proximos),
    sumar_unidades(Vencidos, UV), sumar_unidades(Proximos, UP), umbral_proximo(P),
    nl, writeln('Resumen para tomar decisiones:'),
    format('Lotes registrados: ~d~nUnidades vencidas: ~d~nUnidades que vencen en ~d dias: ~d~n', [Total, UV, P, UP]),
    ( Lotes = [] -> writeln('Agrega lotes para obtener recomendaciones.') ; maplist(recomendar, Lotes) ).
es_vencido(producto(_,_,_,_,F)) :- dias_restantes(F, D), D < 0.
es_por_vencer(producto(_,_,_,_,F)) :- dias_restantes(F, D), umbral_proximo(P), D >= 0, D =< P.
sumar_unidades(Lotes, Total) :- findall(Q, member(producto(_,_,_,Q,_), Lotes), Qs), sum_list(Qs, Total).
% Las mismas reglas alimentan la interfaz de consola y la interfaz grafica.
consejo(D, Cantidad, Consejo) :-
    umbral_urgente(U), umbral_proximo(P),
    ( D < 0 -> Consejo = 'Separar y revisar el protocolo de retiro o descarte.'
    ; D =< U, Cantidad >= 10 -> Consejo = 'Priorizar salida y evaluar promocion; hay varias unidades.'
    ; D =< U -> Consejo = 'Colocar al frente y priorizar su salida.'
    ; D =< P -> Consejo = 'Planear una promocion y revisar la rotacion.'
    ; Consejo = 'Mantener la rotacion habitual y revisar la fecha.' ).
recomendar(producto(Id, Nombre, _, Cantidad, Fecha)) :- dias_restantes(Fecha, D),
    umbral_proximo(P), D =< P, !, consejo(D, Cantidad, Consejo),
    format('Lote #~d (~s): ~w~n', [Id, Nombre, Consejo]).
recomendar(_).
registrar_salida :-
    ( \+ producto(_,_,_,_,_) -> writeln('El inventario esta vacio.')
    ; mostrar_inventario, pedir_entero('ID del lote: ', 1, Id),
      ( producto(Id,N,C,Q,F) -> format('Unidades disponibles: ~d~n', [Q]),
          pedir_entero('Unidades que salen: ', 1, Salida),
          ( Salida =< Q -> retract(producto(Id,N,C,Q,F)), Restantes is Q - Salida,
              ( Restantes > 0 -> assertz(producto(Id,N,C,Restantes,F)) ; true ),
              guardar_inventario, format('Salida registrada. Quedan ~d unidades.~n', [Restantes])
          ; writeln('La salida supera la cantidad disponible. No se hicieron cambios.') )
      ; writeln('No existe un lote con ese ID.') ) ).
% Los ejemplos faltantes se agregan sin modificar los lotes existentes.
ejemplo("Leche entera", "Lacteos", 12, 2).
ejemplo("Huevos frescos", "Huevos", 18, 5).
ejemplo("Harina de trigo", "Abarrotes", 8, 30).
ejemplo("Yogur natural", "Lacteos", 12, 3).
ejemplo("Pan integral", "Panaderia", 5, 0).
ejemplo("Ensalada preparada", "Preparados", 3, -1).
ejemplo("Arroz", "Abarrotes", 20, 45).
ejemplo("Bebida de naranja", "Bebidas", 8, 6).
ejemplo("Atun en lata", "Enlatados", 10, 60).
ejemplo("Aceite vegetal", "Abarrotes", 6, 25).
ejemplo("Mermelada de fresa", "Conservas", 7, 12).
ejemplo("Cafe molido", "Abarrotes", 9, 90).
ejemplo("Manzana roja", "Frutas", 10, 9).
ejemplo("Aguacate", "Frutas", 8, 4).
ejemplo("Platano", "Frutas", 12, 3).
ejemplo("Betabel", "Verduras", 6, 14).
ejemplo("Brocoli", "Verduras", 5, 5).
ejemplo("Repollo", "Verduras", 4, 12).
ejemplo("Zanahoria", "Verduras", 10, 15).
ejemplo("Coliflor", "Verduras", 4, 7).
ejemplo("Cerezas", "Frutas", 5, 4).
ejemplo("Queso", "Lacteos", 8, 10).
ejemplo("Elote", "Verduras", 10, 6).
ejemplo("Berenjena", "Verduras", 5, 7).
ejemplo("Pescado", "Pescados", 3, 2).
ejemplo("Uvas", "Frutas", 8, 5).
ejemplo("Miel", "Abarrotes", 6, 120).
ejemplo("Limon", "Frutas", 10, 15).
ejemplo("Carne de res", "Carnes", 4, 2).
ejemplo("Champinones", "Verduras", 5, 4).
ejemplo("Cebolla", "Verduras", 12, 20).
ejemplo("Naranja", "Frutas", 10, 14).
ejemplo("Pimiento", "Verduras", 7, 8).
ejemplo("Pera", "Frutas", 8, 7).
ejemplo("Pina", "Frutas", 3, 8).
ejemplo("Fresas", "Frutas", 6, 3).
ejemplo("Jitomate", "Verduras", 10, 6).
ejemplo("Sandia", "Frutas", 3, 10).

cargar_ejemplo :-
    cargar_ejemplos(Agregados, Existentes),
    format('Ejemplos agregados: ~d. Ya existentes: ~d.~n', [Agregados, Existentes]).

cargar_ejemplos(Agregados, Existentes) :-
    hoy(Hoy), numero_dia(Hoy, Base),
    findall(ej(N,C,Q,D), ejemplo(N,C,Q,D), Ejemplos),
    agregar_ejemplos(Ejemplos, Base, 0, Agregados, 0, Existentes),
    ( Agregados > 0 -> guardar_inventario ; true ).

agregar_ejemplos([], _, A, A, E, E).
agregar_ejemplos([ej(N,C,Q,D)|Resto], Base, A0, A, E0, E) :-
    nombre_normalizado(N, Normalizado),
    ( producto(_, Nombre, _, _, _), nombre_normalizado(Nombre, Normalizado) ->
        A1 = A0, E1 is E0 + 1
    ; siguiente_id(Id), agregar_ejemplo(Id, N, C, Q, Base, D),
      A1 is A0 + 1, E1 = E0 ),
    agregar_ejemplos(Resto, Base, A1, A, E1, E).

nombre_normalizado(Nombre, Normalizado) :-
    normalize_space(string(SinEspaciosExtra), Nombre),
    string_lower(SinEspaciosExtra, Normalizado).
agregar_ejemplo(Id, N, C, Q, Base, Delta) :-
    Marca is (Base + Delta) * 86400 + 43200,
    stamp_date_time(Marca, date(A,M,D,_,_,_,_,_,_), 'UTC'),
    assertz(producto(Id,N,C,Q,fecha(A,M,D))).
% El archivo contiene terminos de datos, no se ejecuta como codigo Prolog.
cargar_inventario :- archivo_datos(Archivo),
    ( exists_file(Archivo) ->
        catch(setup_call_cleanup(open(Archivo, read, S, [encoding(utf8)]), leer_productos(S), close(S)),
              E, (print_message(error, E), writeln('No se pudo leer el inventario; se detiene el programa para proteger los datos.'), halt(1)))
    ; true ).
leer_productos(S) :- read_term(S, Termino, []),
    ( Termino == end_of_file -> true
    ; ( lote_valido(Termino) -> assertz(Termino) ; throw(error(invalid_inventory_entry(Termino), _)) ), leer_productos(S) ).
lote_valido(producto(Id,N,C,Q,fecha(A,M,D))) :-
    integer(Id), Id > 0, string(N), N \= "", string(C), C \= "", integer(Q), Q > 0,
    integer(A), A >= 1900, A =< 9999, integer(M), between(1,12,M),
    integer(D), dias_del_mes(A,M,Max), between(1,Max,D), \+ producto(Id,_,_,_,_).
guardar_inventario :- archivo_datos(Archivo), atom_concat(Archivo, '.tmp', Temporal),
    catch((setup_call_cleanup(open(Temporal, write, S, [encoding(utf8)]),
            forall(producto(I,N,C,Q,F),
                   write_term(S, producto(I,N,C,Q,F), [quoted(true), fullstop(true), nl(true)])),
            close(S)), rename_file(Temporal, Archivo)),
          E, (print_message(error, E), writeln('No se pudieron guardar los cambios; el programa se detendra.'), halt(1))).
:- initialization(iniciar, main).
