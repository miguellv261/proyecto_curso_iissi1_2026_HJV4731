-- =====================================================================
-- 3. CURSORES Y LISTADOS DE CONSULTAS (IISSIFIT)
-- =====================================================================

USE iissifit;

DELIMITER //

-- ---------------------------------------------------------------------
-- CURSOR: Recorre inscripciones vigentes y marca como caducadas las vencidas
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE p_actualizar_inscripciones_caducadas()
BEGIN
    DECLARE v_fin INT DEFAULT 0;
    DECLARE v_inscripcionId INT;
    DECLARE v_fechaFin DATE;
    DECLARE v_actualizadas INT DEFAULT 0;

    DECLARE cur_inscripciones CURSOR FOR
        SELECT inscripcionId, fechaFin
        FROM Inscripciones
        WHERE estado = 'vigente';

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_fin = 1;

    OPEN cur_inscripciones;

    bucle_inscripciones: LOOP
        FETCH cur_inscripciones INTO v_inscripcionId, v_fechaFin;
        IF v_fin = 1 THEN
            LEAVE bucle_inscripciones;
        END IF;

        IF v_fechaFin < CURDATE() THEN
            UPDATE Inscripciones
            SET estado = 'caducada'
            WHERE inscripcionId = v_inscripcionId;
            SET v_actualizadas = v_actualizadas + 1;
        END IF;
    END LOOP;

    CLOSE cur_inscripciones;

    SELECT v_actualizadas AS inscripcionesCaducadasActualizadas;
END //

DELIMITER ;

-- ---------------------------------------------------------------------
-- CONSULTAS (DQL) DE LOS REQUISITOS FUNCIONALES
-- ---------------------------------------------------------------------

-- R.F.01: Listado completo de socios con su membresía actual (si tienen)
SELECT u.usuarioId, u.nombre, u.apellidos, u.dni, s.estado,
       COALESCE(m.nombre, 'Sin membresía') AS membresiaActual
FROM Usuarios u
JOIN Socios s ON u.usuarioId = s.usuarioId
LEFT JOIN Membresias m ON s.membresiaActualId = m.membresiaId
ORDER BY u.apellidos, u.nombre;

-- R.F.13: Listado de entrenadores con el número de clases programadas que imparten
SELECT u.usuarioId, u.nombre, u.apellidos, e.especialidad, e.estadoLaboral,
       COUNT(c.claseId) AS clasesProgramadas
FROM Usuarios u
JOIN Entrenadores e ON u.usuarioId = e.usuarioId
LEFT JOIN Clases c ON e.usuarioId = c.entrenadorId AND c.estado = 'programada'
GROUP BY u.usuarioId, u.nombre, u.apellidos, e.especialidad, e.estadoLaboral
ORDER BY clasesProgramadas DESC;

-- R.F.21 y R.F.38: Clases programadas (no canceladas) con entrenador, sala y plazas libres
SELECT c.claseId, c.nombre AS clase, c.fecha, c.horaInicio, c.duracionMinutos,
       CONCAT(u.nombre, ' ', u.apellidos) AS entrenador,
       sa.nombre AS sala,
       c.maxParticipantes,
       f_plazas_disponibles(c.claseId) AS plazasDisponibles
FROM Clases c
JOIN Entrenadores e ON c.entrenadorId = e.usuarioId
JOIN Usuarios u ON e.usuarioId = u.usuarioId
JOIN Salas sa ON c.salaId = sa.salaId
WHERE c.estado <> 'cancelada'
ORDER BY c.fecha, c.horaInicio;

-- R.F.25: Listado de reservas activas por socio
SELECT r.reservaId,
       CONCAT(u.nombre, ' ', u.apellidos) AS socio,
       c.nombre AS clase,
       c.fecha,
       c.horaInicio,
       r.fechaHoraRealizacion,
       r.estado
FROM Reservas r
JOIN Socios s ON r.socioId = s.usuarioId
JOIN Usuarios u ON s.usuarioId = u.usuarioId
JOIN Clases c ON r.claseId = c.claseId
WHERE r.estado = 'activa'
ORDER BY c.fecha, c.horaInicio;

-- R.F.29: Listado de pagos completados con socio y membresía, e ingresos totales por membresía
SELECT m.nombre AS membresia,
       COUNT(p.pagoId) AS numeroPagos,
       COALESCE(SUM(p.importe), 0.00) AS totalIngresado
FROM Membresias m
LEFT JOIN Inscripciones i ON m.membresiaId = i.membresiaId
LEFT JOIN Pagos p ON i.inscripcionId = p.inscripcionId AND p.estado = 'completado'
GROUP BY m.membresiaId, m.nombre
ORDER BY totalIngresado DESC;

-- Consulta analítica: Socios activos que aún no han hecho ninguna reserva
SELECT u.usuarioId, u.nombre, u.apellidos, u.email
FROM Usuarios u
JOIN Socios s ON u.usuarioId = s.usuarioId
LEFT JOIN Reservas r ON s.usuarioId = r.socioId AND r.estado = 'activa'
WHERE s.estado = 'activo' AND r.reservaId IS NULL;
CALL p_actualizar_inscripciones_caducadas();
