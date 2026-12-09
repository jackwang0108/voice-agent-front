"""Forward completed acoustic turns to the Voice Agent Harness ingress."""

import asyncio
import json
import logging
from uuid import NAMESPACE_URL, uuid5

import aiohttp

from xtalk import EventBus, Manager
from xtalk.events import ASRResultFinal, ErrorOccurred

logger = logging.getLogger(__name__)


class A01Manager(Manager):
    """Deliver one A01 payload per acoustic turn through a session event bus."""

    def __init__(
        self, event_bus: EventBus, session_id: str, config: dict
    ) -> None:
        """Bind delivery to the active session and configured Harness URL.

        Parameters
        ----------
        event_bus : EventBus
            Event bus for the WebSocket session.
        session_id : str
            Server-assigned session identifier.
        config : dict
            Service configuration containing the A01 settings.
        """
        self.event_bus = event_bus
        self.session_id = session_id
        self.url = config["a01"].get("url")
        self._last_turn_id = 0
        self._delivery_lock = asyncio.Lock()

    @Manager.event_handler(ASRResultFinal)
    async def _deliver(self, event: ASRResultFinal) -> None:
        """Submit only non-empty acoustic finals with a deterministic request ID."""
        text = event.text.strip()
        if event.origin != "asr" or not text:
            return
        async with self._delivery_lock:
            if event.turn_id <= self._last_turn_id:
                return
            self._last_turn_id = event.turn_id
            source_turn_id = str(event.turn_id)
            request_id = str(
                uuid5(NAMESPACE_URL, f"xtalk:a01:{self.session_id}:{source_turn_id}")
            )
            await self._post({
                "request_id": request_id,
                "session_id": self.session_id,
                "source_turn_id": source_turn_id,
                "text": text,
            })

    async def _post(self, payload: dict[str, str]) -> None:
        """Send one ordered payload or print it for a local demonstration."""
        if not self.url:
            logger.info("A01 %s", json.dumps(payload, ensure_ascii=False))
            return

        request_id = payload["request_id"]
        timeout = aiohttp.ClientTimeout(total=5)
        try:
            async with aiohttp.ClientSession(timeout=timeout) as client:
                async with client.post(self.url, json=payload, allow_redirects=False) as response:
                    if 200 <= response.status < 300:
                        logger.info("A01 accepted request_id=%s", request_id)
                        return
                    reason = f"HTTP {response.status}"
        except (aiohttp.ClientError, TimeoutError) as error:
            reason = type(error).__name__
        message = f"A01 delivery unconfirmed (request_id={request_id}, {reason})"
        logger.warning(message)
        await self.event_bus.publish(
            ErrorOccurred(session_id=self.session_id, error_type="a01", error_message=message)
        )

    async def shutdown(self) -> None:
        """Release the manager after the session event bus drains."""
