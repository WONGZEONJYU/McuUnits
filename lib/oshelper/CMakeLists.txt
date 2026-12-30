McuUnitsAddModule(
    NAME OsHelper
    INCLUDES_PATH ${CMAKE_CURRENT_SOURCE_DIR}/inc
    SOURCES_PATH ${CMAKE_CURRENT_SOURCE_DIR}/src
    LINK_LIB XGlobal XTools XAtomic XMemory XContainer XCallable
    FREERTOS ON
)
