# sensors_keep_writing_usage.py

import sys
import time
from random import random, choice
from datetime import datetime
from sensors.sensor_writer import SensorDataWriter
from sensors.sensor_reader import SensorDataReader
from sensors.log import logger

def read_realtime_data():
    pass

if __name__ == '__main__':

    _, data_path = sys.argv
    print(data_path)

    contents = open(data_path, 'r').read().strip()
    lines = contents.split('\n')

    names = lines[0].split()
    logger.debug(f'{names=}')

    data = []
    for line in lines[1:]:
        values = [float(e) for e in line.split('\t')[1:]]
        print(values)
        data.append(values)

    reader = SensorDataReader()

    # 创建写入器实例
    writer = SensorDataWriter()

    for values in data:
        bwd = [{
            'sensor_id': n,
            'value': v,
        } for v, n in zip(values, names)]
        writer.batch_write_data(bwd)
        time.sleep(0.1)

    exit(0)

    reader = SensorDataReader()

    # 创建写入器实例
    writer = SensorDataWriter()

    while True:
        sensors = reader.get_sensor_info()
        print(sensors)

        # 写入一些测试数据
        test_data = [{
            'sensor_id': e['sensor_id'],
            'value': random()
        } for e in sensors]
        writer.batch_write_data(test_data)

        # 写入带时间戳的数据
        sensor = choice(sensors)
        custom_time = datetime.now()
        writer.write_sensor_data(sensor['sensor_id'], random(), custom_time)

        time.sleep(10 + random() * 5)
