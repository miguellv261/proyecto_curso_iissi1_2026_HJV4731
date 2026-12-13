-- =====================================================================
-- 2. FUNCIONES Y PROCEDIMIENTOS ALMACENADOS (IISSIFIT)
-- =====================================================================

USE iissifit;

DELIMITER //

-- ---------------------------------------------------------------------
-- FUNCIÓN 1 (R.F.38): Plazas disponibles de una clase
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION f_plazas_disponibles(p_claseId INT)
RETURNS INT
DETERMINISTIC
BEGIN
    DECLARE v_max INT DEFAULT 0;
    DECLARE v_ocupadas INT DEFAULT 0;

    SELECT maxParticipantes INTO v_max
    FROM Clases
    WHERE claseId = p_claseId AND estado <> 'cancelada';

    IF v_max IS NULL THEN
        RETURN 0;
    END IF;

    SELECT COUNT(*) INTO v_ocupadas
    FROM Reservas
    WHERE claseId = p_claseId AND estado = 'activa';

    RETURN GREATEST(v_max - v_ocupadas, 0);
END //

-- ---------------------------------------------------------------------
-- FUNCIÓN 2 (RN-01): Comprueba si un socio tiene membresía vigente en una fecha
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION f_tiene_membresia_vigente(p_socioId INT, p_fecha DATE)
RETURNS BOOLEAN
DETERMINISTIC
BEGIN
    DECLARE v_vigente INT DEFAULT 0;

    SELECT COUNT(*) INTO v_vigente
    FROM Inscripciones
    WHERE socioId = p_socioId
      AND estado = 'vigente'
      AND p_fecha BETWEEN fechaInicio AND fechaFin;

    RETURN v_vigente > 0;
END //

-- ---------------------------------------------------------------------
-- FUNCIÓN 3 (R.F.32): Ingresos totales completados en un mes y año
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION f_ingresos_mensuales(p_anio INT, p_mes INT)
RETURNS DECIMAL(10,2)
DETERMINISTIC
BEGIN
    DECLARE v_total DECIMAL(10,2);

    SELECT COALESCE(SUM(importe), 0.00) INTO v_total
    FROM Pagos
    WHERE estado = 'completado'
      AND YEAR(fecha) = p_anio
      AND MONTH(fecha) = p_mes;

    RETURN v_total;
END //

-- ---------------------------------------------------------------------
-- PROCEDIMIENTO 1 (R.F.02): Registrar un nuevo socio (Usuarios + Socios)
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE p_registrar_socio(
    IN p_dni VARCHAR(15),
    IN p_nombre VARCHAR(60),
    IN p_apellidos VARCHAR(100),
    IN p_email VARCHAR(120),
    IN p_telefono VARCHAR(20),
    IN p_contrasena VARCHAR(255),
    IN p_fechaNacimiento DATE,
    IN p_direccion VARCHAR(200)
)
BEGIN
    DECLARE v_nuevoId INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    INSERT INTO Usuarios (dni, nombre, apellidos, email, telefono, contrasena, fechaAlta, tipoUsuario)
    VALUES (p_dni, p_nombre, p_apellidos, p_email, p_telefono, p_contrasena, CURDATE(), 'Socio');

    SET v_nuevoId = LAST_INSERT_ID();

    INSERT INTO Socios (usuarioId, fechaNacimiento, direccion, estado)
    VALUES (v_nuevoId, p_fechaNacimiento, p_direccion, 'activo');

    COMMIT;
END //

-- ---------------------------------------------------------------------
-- PROCEDIMIENTO 2 (R.F.37 + R.F.30): Asignar/renovar membresía y registrar pago
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE p_asignar_renovar_membresia(
    IN p_socioId INT,
    IN p_membresiaId INT,
    IN p_metodoPago ENUM('efectivo', 'tarjeta', 'transferencia')
)
BEGIN
    DECLARE v_precio DECIMAL(8,2);
    DECLARE v_duracion INT;
    DECLARE v_estadoMembresia VARCHAR(20);
    DECLARE v_nombreMembresia VARCHAR(80);
    DECLARE v_inscripcionId INT;
    DECLARE v_socioExiste INT DEFAULT 0;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;

    SELECT COUNT(*) INTO v_socioExiste FROM Socios WHERE usuarioId = p_socioId;
    IF v_socioExiste = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El socio especificado no existe.';
    END IF;

    SELECT precio, duracionDias, estadoDisponibilidad, nombre
    INTO v_precio, v_duracion, v_estadoMembresia, v_nombreMembresia
    FROM Membresias
    WHERE membresiaId = p_membresiaId;

    IF v_estadoMembresia IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La membresía especificada no existe.';
    END IF;

    IF v_estadoMembresia <> 'disponible' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Solo se pueden asignar membresías disponibles.';
    END IF;

    -- Marcar inscripciones previas vigentes como caducadas al renovar
    UPDATE Inscripciones
    SET estado = 'caducada'
    WHERE socioId = p_socioId AND estado = 'vigente';

    -- Crear nueva inscripción
    INSERT INTO Inscripciones (socioId, membresiaId, fechaInicio, fechaFin, estado)
    VALUES (p_socioId, p_membresiaId, CURDATE(), DATE_ADD(CURDATE(), INTERVAL v_duracion DAY), 'vigente');

    SET v_inscripcionId = LAST_INSERT_ID();

    -- Actualizar referencia actual en Socios
    UPDATE Socios
    SET membresiaActualId = p_membresiaId,
        fechaInicioMembresia = CURDATE(),
        estado = 'activo'
    WHERE usuarioId = p_socioId;

    -- Registrar el pago asociado (si precio > 0)
    IF v_precio > 0 THEN
        INSERT INTO Pagos (inscripcionId, fecha, importe, metodoPago, concepto, estado)
        VALUES (v_inscripcionId, CURDATE(), v_precio, p_metodoPago, CONCAT('Contratación/Renovación ', v_nombreMembresia), 'completado');
    END IF;

    COMMIT;
END //

-- ---------------------------------------------------------------------
-- PROCEDIMIENTO 3 (R.F.26): Realizar una reserva
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE p_realizar_reserva(
    IN p_socioId INT,
    IN p_claseId INT
)
BEGIN
    INSERT INTO Reservas (socioId, claseId, fechaHoraRealizacion, estado)
    VALUES (p_socioId, p_claseId, NOW(), 'activa');
END //

-- ---------------------------------------------------------------------
-- PROCEDIMIENTO 4 (R.F.27): Cancelar una reserva
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE p_cancelar_reserva(
    IN p_reservaId INT
)
BEGIN
    DECLARE v_existe INT DEFAULT 0;

    SELECT COUNT(*) INTO v_existe FROM Reservas WHERE reservaId = p_reservaId;
    IF v_existe = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La reserva no existe.';
    END IF;

    UPDATE Reservas
    SET estado = 'cancelada'
    WHERE reservaId = p_reservaId;
END //

DELIMITER ;
