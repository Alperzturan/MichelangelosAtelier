import logging

import uvicorn

from app.core.config import settings

logger = logging.getLogger("atelier.server")

if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO)
    logger.info("Starting API on %s:%s (%s)", settings.HOST, settings.PORT, settings.ENVIRONMENT)
    uvicorn.run(
        "app.main:app",
        host=settings.HOST,
        port=settings.PORT,
        reload=settings.DEBUG,
    )
