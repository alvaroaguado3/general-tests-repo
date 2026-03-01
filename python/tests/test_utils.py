"""
Tests for utility functions.
"""

import pytest
from pathlib import Path
from python.modules.utils import get_data_path, get_project_root


def test_get_data_path():
    """Test data path retrieval."""
    raw_path = get_data_path('raw')
    assert raw_path.exists()
    assert raw_path.name == 'raw'


def test_get_project_root():
    """Test project root retrieval."""
    root = get_project_root()
    assert root.exists()
    assert (root / 'README.md').exists()


if __name__ == '__main__':
    pytest.main([__file__, '-v'])
