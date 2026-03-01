"""
Utility functions for common operations.
"""

import logging
from pathlib import Path
from dotenv import load_dotenv
import os


def setup_logging(log_level=logging.INFO):
    """
    Configure logging for the project.
    
    Args:
        log_level: Logging level (default: logging.INFO)
    """
    logging.basicConfig(
        level=log_level,
        format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
    )


def load_environment():
    """Load environment variables from .env file."""
    env_path = Path(__file__).parent.parent.parent / '.env'
    load_dotenv(env_path)


def get_data_path(data_type='raw'):
    """
    Get the path to data directory.
    
    Args:
        data_type: 'raw' or 'processed'
    
    Returns:
        Path object to the data directory
    """
    base_path = Path(__file__).parent.parent.parent / 'data' / data_type
    base_path.mkdir(parents=True, exist_ok=True)
    return base_path


def get_project_root():
    """Get the root directory of the project."""
    return Path(__file__).parent.parent.parent
