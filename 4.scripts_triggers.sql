-- =====================================================================
-- 4. TRIGGERS DE REGLAS DE NEGOCIO E INTEGRIDAD (IISSIFIT)
-- =====================================================================

USE iissifit;

DELIMITER //

-- ---------------------------------------------------------------------
-- HERENCIA DISJUNTA: Garantizar coherencia entre tipoUsuario y subtipos
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER t_bi_socio_tipo
BEFORE INSERT ON Socios
FOR EACH ROW
BEGIN
    DECLARE v_tipo VARCHAR(20);
    SELECT tipoUsuario INTO v_tipo FROM Usuarios WHERE usuarioId = NEW.usuarioId;
    IF v_tipo <> 'Socio' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El usuario debe tener tipoUsuario = Socio.';
    END IF;
END //

CREATE OR REPLACE TRIGGER t_bi_entrenador_tipo
BEFORE INSERT ON Entrenadores
FOR EACH ROW
BEGIN
    DECLARE v_tipo VARCHAR(20);
    SELECT tipoUsuario INTO v_tipo FROM Usuarios WHERE usuarioId = NEW.usuarioId;
    IF v_tipo <> 'Entrenador' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El usuario debe tener tipoUsuario = Entrenador.';
    END IF;
END //

CREATE OR REPLACE TRIGGER t_bi_admin_tipo
BEFORE INSERT ON Administradores
FOR EACH ROW
BEGIN
    DECLARE v_tipo VARCHAR(20);
    SELECT tipoUsuario INTO v_tipo FROM Usuarios WHERE usuarioId = NEW.usuarioId;
    IF v_tipo <> 'Administrador' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El usuario debe tener tipoUsuario = Administrador.';
    END IF;
END //

-- ---------------------------------------------------------------------
-- R.F.08: No permitir eliminar al único administrador del sistema
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER t_bd_unico_administrador
BEFORE DELETE ON Administradores
FOR EACH ROW
BEGIN
    DECLARE v_totalAdmins INT;
    SELECT COUNT(*) INTO v_totalAdmins FROM Administradores;
    IF v_totalAdmins <= 1 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'No se puede eliminar al único administrador del sistema.';
    END IF;
END //

-- ---------------------------------------------------------------------
-- RN-02 + RN-04 + RN-05 (Entrenador): Validación al crear una clase
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER t_bi_validar_clase
BEFORE INSERT ON Clases
FOR EACH ROW
BEGIN
    DECLARE v_aforoSala INT;
    DECLARE v_estadoSala VARCHAR(20);
    DECLARE v_estadoEntrenador VARCHAR(20);
    DECLARE v_horaFinNueva TIME;
    DECLARE v_solapeEntrenador INT DEFAULT 0;
    DECLARE v_solapeSala INT DEFAULT 0;

    -- 1. Comprobar sala disponible y RN-02 (maxParticipantes <= aforoMaximo)
    SELECT aforoMaximo, estadoDisponibilidad
    INTO v_aforoSala, v_estadoSala
    FROM Salas
    WHERE salaId = NEW.salaId;

    IF v_estadoSala <> 'disponible' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'La sala seleccionada no está disponible.';
    END IF;

    IF NEW.maxParticipantes > v_aforoSala THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RN-02: El máximo de participantes supera el aforo de la sala.';
    END IF;

    -- 2. Comprobar que el entrenador está activo (RN-05)
    SELECT estadoLaboral INTO v_estadoEntrenador
    FROM Entrenadores
    WHERE usuarioId = NEW.entrenadorId;

    IF v_estadoEntrenador <> 'activo' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'El entrenador no está activo y no puede impartir clases.';
    END IF;

    -- 3. RN-04: Comprobar solapamiento horario de entrenador y sala
    IF NEW.estado <> 'cancelada' THEN
        SET v_horaFinNueva = ADDTIME(NEW.horaInicio, SEC_TO_TIME(NEW.duracionMinutos * 60));

        SELECT COUNT(*) INTO v_solapeEntrenador
        FROM Clases
        WHERE entrenadorId = NEW.entrenadorId
          AND fecha = NEW.fecha
          AND estado <> 'cancelada'
          AND NEW.horaInicio < ADDTIME(horaInicio, SEC_TO_TIME(duracionMinutos * 60))
          AND v_horaFinNueva > horaInicio;

        IF v_solapeEntrenador > 0 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RN-04: El entrenador ya imparte otra clase en ese horario.';
        END IF;

        SELECT COUNT(*) INTO v_solapeSala
        FROM Clases
        WHERE salaId = NEW.salaId
          AND fecha = NEW.fecha
          AND estado <> 'cancelada'
          AND NEW.horaInicio < ADDTIME(horaInicio, SEC_TO_TIME(duracionMinutos * 60))
          AND v_horaFinNueva > horaInicio;

        IF v_solapeSala > 0 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RN-04: La sala ya está ocupada por otra clase en ese horario.';
        END IF;
    END IF;
END //

-- ---------------------------------------------------------------------
-- RN-02 + RN-04 + R.F.23: Validación al actualizar una clase
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER t_bu_validar_clase
BEFORE UPDATE ON Clases
FOR EACH ROW
BEGIN
    DECLARE v_aforoSala INT;
    DECLARE v_reservasActivas INT DEFAULT 0;
    DECLARE v_horaFinNueva TIME;
    DECLARE v_solapeEntrenador INT DEFAULT 0;
    DECLARE v_solapeSala INT DEFAULT 0;

    SELECT aforoMaximo INTO v_aforoSala FROM Salas WHERE salaId = NEW.salaId;
    IF NEW.maxParticipantes > v_aforoSala THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RN-02: El máximo de participantes supera el aforo de la sala.';
    END IF;

    SELECT COUNT(*) INTO v_reservasActivas
    FROM Reservas
    WHERE claseId = NEW.claseId AND estado = 'activa';

    IF NEW.maxParticipantes < v_reservasActivas THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RN-02: No puede reducirse el cupo por debajo de las reservas activas.';
    END IF;

    IF NEW.estado <> 'cancelada' THEN
        SET v_horaFinNueva = ADDTIME(NEW.horaInicio, SEC_TO_TIME(NEW.duracionMinutos * 60));

        SELECT COUNT(*) INTO v_solapeEntrenador
        FROM Clases
        WHERE claseId <> NEW.claseId
          AND entrenadorId = NEW.entrenadorId
          AND fecha = NEW.fecha
          AND estado <> 'cancelada'
          AND NEW.horaInicio < ADDTIME(horaInicio, SEC_TO_TIME(duracionMinutos * 60))
          AND v_horaFinNueva > horaInicio;

        IF v_solapeEntrenador > 0 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RN-04: El entrenador ya tiene otra clase en ese horario.';
        END IF;

        SELECT COUNT(*) INTO v_solapeSala
        FROM Clases
        WHERE claseId <> NEW.claseId
          AND salaId = NEW.salaId
          AND fecha = NEW.fecha
          AND estado <> 'cancelada'
          AND NEW.horaInicio < ADDTIME(horaInicio, SEC_TO_TIME(duracionMinutos * 60))
          AND v_horaFinNueva > horaInicio;

        IF v_solapeSala > 0 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RN-04: La sala ya está ocupada en ese horario.';
        END IF;
    END IF;
END //

-- ---------------------------------------------------------------------
-- R.F.19 + RN-02: No reducir aforo de sala por debajo de sus clases
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER t_bu_sala_aforo
BEFORE UPDATE ON Salas
FOR EACH ROW
BEGIN
    DECLARE v_maxClase INT DEFAULT 0;

    SELECT COALESCE(MAX(maxParticipantes), 0) INTO v_maxClase
    FROM Clases
    WHERE salaId = NEW.salaId AND estado = 'programada';

    IF NEW.aforoMaximo < v_maxClase THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RN-02: No se puede reducir el aforo por debajo de una clase asignada.';
    END IF;
END //

-- ---------------------------------------------------------------------
-- RN-01 + RN-02 + RN-03: Validación al crear una reserva
-- ---------------------------------------------------------------------
CREATE OR REPLACE TRIGGER t_bi_validar_reserva
BEFORE INSERT ON Reservas
FOR EACH ROW
BEGIN
    DECLARE v_estadoSocio VARCHAR(20);
    DECLARE v_estadoClase VARCHAR(20);
    DECLARE v_fechaClase DATE;
    DECLARE v_horaInicio TIME;
    DECLARE v_duracion INT;
    DECLARE v_horaFin TIME;
    DECLARE v_maxParticipantes INT;
    DECLARE v_reservasActivas INT DEFAULT 0;
    DECLARE v_membresiaVigente INT DEFAULT 0;
    DECLARE v_solapeSocio INT DEFAULT 0;

    IF NEW.estado = 'activa' THEN
        -- 1. RN-01: Socio debe estar activo
        SELECT estado INTO v_estadoSocio FROM Socios WHERE usuarioId = NEW.socioId;
        IF v_estadoSocio <> 'activo' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RN-01: Solo los socios activos pueden realizar reservas.';
        END IF;

        -- 2. Obtener datos de la clase
        SELECT estado, fecha, horaInicio, duracionMinutos, maxParticipantes
        INTO v_estadoClase, v_fechaClase, v_horaInicio, v_duracion, v_maxParticipantes
        FROM Clases
        WHERE claseId = NEW.claseId;

        IF v_estadoClase <> 'programada' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'No se puede reservar en una clase cancelada o finalizada.';
        END IF;

        -- 3. RN-01: Socio debe tener membresía vigente para la fecha de la clase
        SELECT COUNT(*) INTO v_membresiaVigente
        FROM Inscripciones
        WHERE socioId = NEW.socioId
          AND estado = 'vigente'
          AND v_fechaClase BETWEEN fechaInicio AND fechaFin;

        IF v_membresiaVigente = 0 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RN-01: El socio no dispone de una membresía vigente.';
        END IF;

        -- 4. RN-01 y RN-02: Deben quedar plazas disponibles
        SELECT COUNT(*) INTO v_reservasActivas
        FROM Reservas
        WHERE claseId = NEW.claseId AND estado = 'activa';

        IF v_reservasActivas >= v_maxParticipantes THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RN-02: No quedan plazas disponibles en esta clase.';
        END IF;

        -- 5. RN-03: El socio no puede tener otra reserva activa solapada
        SET v_horaFin = ADDTIME(v_horaInicio, SEC_TO_TIME(v_duracion * 60));

        SELECT COUNT(*) INTO v_solapeSocio
        FROM Reservas r
        JOIN Clases c ON r.claseId = c.claseId
        WHERE r.socioId = NEW.socioId
          AND r.estado = 'activa'
          AND c.fecha = v_fechaClase
          AND c.estado <> 'cancelada'
          AND v_horaInicio < ADDTIME(c.horaInicio, SEC_TO_TIME(c.duracionMinutos * 60))
          AND v_horaFin > c.horaInicio;

        IF v_solapeSocio > 0 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RN-03: El socio ya tiene una reserva activa en ese horario.';
        END IF;
    END IF;
END //

DELIMITER ;
